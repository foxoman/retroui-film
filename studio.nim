## A film studio for retroui apps: the window kept in memory, a clock of its own, a hand that
## clicks and types, type that moves, a small synthesizer, and ffmpeg at the end.
##
## A film is a list of scenes. A scene is a proc that gives the picture of its frame `f`:
##
## .. code-block:: nim
##   import retroui, studio
##   proc hello(f: int): Bitmap = sheet(proc () =
##     fill(rect(0, 0, W, H), color(0, 128, 128))
##     rise(90, 200, "Hello.", 180, color(255, 255, 255), float(f), 4))
##   runFilm("My film", @[scene("hello", 8, hello)])  # (8 beats: 4 seconds)
##
## Copy this file and starter.nim beside your app; film.nim is a whole film made with it.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net -- sultan@foxoman.net

import std/[algorithm, math, os, osproc, sequtils, streams, strutils, tables, random, times]
from std/unicode import runes, runeLen, runeAtPos, `$`
import retroui
import retroui/[headless, imaging, parallel]
from retroui/drive import parseKey
import retroui/uirelays/[coords, input, screen]
from retroui/gfx import presentWait, readFramePicture, systemFontOff
export headless, input, coords.Rect

const
  Fps* = 30
  Beat* = 15                      ## frames in a beat: 120 beats a minute
  Rate* = 44100                   ## the sound's samples a second

type
  Scene* = tuple[name: string; beats: int; draw: proc (f: int): Bitmap]
    ## A part of the film: `draw(f)` is its frame `f`, from 0. Frames are asked for in order.

proc scene*(name: string; beats: int; draw: proc (f: int): Bitmap): Scene = (name, beats, draw)

var
  W* = 1920                       ## the film's size: 1920 x 1080, or 1080 x 1920 with --tall
  H* = 1080

template tall*(): bool = H > W
proc shape*[T](wide, high: T): T = (if H > W: high else: wide)
  ## One value for the wide film, another for the tall one.

# ---- the window that is a video -------------------------------------------------------------------

var
  winW, winH: int
  mem: seq[uint32]                # what the kit drew last
  shown = false                   # the frame was put in `mem`
  onSheet = false                 # it is the film's page, not a window of the app's
  nodes: seq[AccessNode]          # the controls of the window drawn last
  aMouse = false                  # the hand holds a mouse: an app is filmed on a computer
  clock = 1000                    # the kit's clock: a frame of the film is 1000 / 30 ms

proc openStudio(title: string) =
  setUiFont(ufSans)               # (the same letters on every computer)
  winW = W
  winH = H
  mem.setLen(W * H)
  useHeadless(W, H)
  windowRelays.getWindowLayout = proc (): ScreenLayout =
    ScreenLayout(width: winW, height: winH, scaleX: 1, scaleY: 1, uiScale: 100)
  drawRelays.blitRGBA = proc (p: ptr UncheckedArray[uint32]; w, h: int; dst: Rect; f: RGBAFormat): bool =
    shown = true
    for y in 0 ..< h:
      if dst.y + y in 0 ..< winH:
        copyMem(addr mem[(dst.y + y) * winW + dst.x], addr p[y * w], min(w, winW - dst.x) * 4)
    true
  startApp(title & " film", W, H)  # (not the app's own name: its settings and its crash report are its own)
  inputRelays.getTicks = proc (): int = clock
  setBaseTextSize(12)
  accessKeep = true               # (each control's name and place kept: the hand finds them by it)

proc pass*(w, h: int; look: UiLook; theme: Theme; scale: int; body: proc (); touch = false; em = 12.0): Bitmap =
  ## One window of the kit, `w` by `h`, in a look: its frame run and drawn, as a picture.
  winW = w
  winH = h
  if mem.len < w * h: mem.setLen(w * h)
  uiLook = look
  setBaseTextSize(em)
  setUiScale(scale)
  setTouchScreen(touch)           # (takes the window's new size in too)
  ui.theme = theme
  # (a frame that asks at once for another -- a window just opened, its sizes found -- is not
  # shown: the next one is)
  for again in 0 .. 3:
    shown = false
    if again == 3: readFramePicture()
    discard beginFrame()
    body()
    endFrame()
    if shown: break
  presentWait()
  if not onSheet: nodes = accessLast
  result = newBitmap(w, h)
  for i in 0 ..< w * h: result.px[i] = mem[i] or 0xFF000000'u32
  result.opaque = true
  changed(result)

proc sheet*(body: proc ()): Bitmap =
  ## The film's own page: type and pictures laid on it at whole pixels.
  let held = ui.drag              # (what is dragged is dragged in its window, not on the page)
  ui.drag = DragInfo()
  onSheet = true
  result = pass(W, H, lookClassic, Classic, 100, body)
  onSheet = false
  ui.drag = held

var filmWindows*: Table[string, ref MdiWindow]

proc filmWindow*(key, title: string; w, h: int; look: UiLook; theme: Theme; scale: int; body: proc ()): Bitmap =
  ## A window with the look's own frame and title bar round `body`.
  if key notin filmWindows: filmWindows[key] = (ref MdiWindow)(open: true, noPin: true)
  let m = filmWindows[key]
  m.title = title
  m.r = rect(0, 0, w, h)
  pass(w, h, look, theme, scale, proc () =
    pushFrame(rect(0, 0, w, h))
    if beginMdi(h, key, theme.window):
      mdiWindow(m[]): body()
      endMdi()
    discard popFrame())

proc rounded*(b: Bitmap; radius: float): Bitmap =
  ## Its corners cut round, their edge soft.
  if radius > 0:
    let n = int(ceil(radius))
    for y in 0 ..< n:
      for x in 0 ..< n:
        let d = hypot(radius - float(x) - 0.5, radius - float(y) - 0.5) - radius
        let a = uint32(clamp(0.5 - d, 0.0, 1.0) * 255)
        for i in [y * b.w + x, y * b.w + b.w - 1 - x, (b.h - 1 - y) * b.w + x, (b.h - 1 - y) * b.w + b.w - 1 - x]:
          b.px[i] = (b.px[i] and 0xFFFFFF'u32) or (a shl 24)
    b.opaque = false
    changed(b)
  b

# ---- a camera -------------------------------------------------------------------------------------

type View* = object               ## Where the camera looks, and from where.
  x*, y*: float                   ## what it looks at: 0 to 1 across the picture, and down it
  zoom*: float                    ## 1: the whole picture just fits the page; 3: three times that
  tilt*, turn*: float             ## in degrees: leaned back, and turned on the table

proc view*(x = 0.5, y = 0.5, zoom = 1.0; tilt = 0.0; turn = 0.0): View =
  View(x: x, y: y, zoom: zoom, tilt: tilt, turn: turn)

proc lerp*(a, b: View; t: float): View =
  ## Between two views: a shot that drifts is `lerp(a, b, f / last)`.
  proc on(a, b: float): float = a + (b - a) * t
  View(x: on(a.x, b.x), y: on(a.y, b.y), zoom: a.zoom * pow(b.zoom / a.zoom, t), tilt: on(a.tilt, b.tilt), turn: on(a.turn, b.turn))

const Lanes = 0x00FF00FF'u32

proc mix(a, b, t: uint32): uint32 {.inline.} =
  ## (`a` to `b` by `t` of 256, the four channels two at a time)
  let x = (((a and Lanes) * (256 - t) + (b and Lanes) * t) shr 8) and Lanes
  let y = (((a shr 8) and Lanes) * (256 - t) + ((b shr 8) and Lanes) * t) and not Lanes
  x or y

proc argb(c: Color): uint32 = 0xFF000000'u32 or uint32(c.r) shl 16 or uint32(c.g) shl 8 or uint32(c.b)

type Plane = object               # a picture's pixels, while it is worked on
  w, h: int
  px: seq[uint32]

proc half(p: ptr UncheckedArray[uint32]; w, h: int): Plane =
  ## Half as large, each pixel the mean of four.
  let (nw, nh) = (max(1, w div 2), max(1, h div 2))
  result = Plane(w: nw, h: nh, px: newSeqUninit[uint32](nw * nh))
  let to = cast[ptr UncheckedArray[uint32]](addr result.px[0])
  parallelFor(nh, proc (lo, hi: int) =
    for y in lo ..< hi:
      let (a, b) = (y * 2 * w, min(y * 2 + 1, h - 1) * w)
      for x in 0 ..< nw:
        let x1 = min(x * 2 + 1, w - 1)
        let (p0, p1, p2, p3) = (p[a + x * 2], p[a + x1], p[b + x * 2], p[b + x1])
        let even = (((p0 and Lanes) + (p1 and Lanes) + (p2 and Lanes) + (p3 and Lanes) + 0x00020002'u32) shr 2) and Lanes
        let odd = (((p0 shr 8) and Lanes) + ((p1 shr 8) and Lanes) + ((p2 shr 8) and Lanes) + ((p3 shr 8) and Lanes) + 0x00020002'u32) shr 2
        to[y * nw + x] = even or ((odd and Lanes) shl 8))

proc soften(p: var Plane; r: int) =
  ## Out of focus: the mean of `r` pixels to each side, across and down, twice.
  let (w, h) = (p.w, p.h)
  var other = newSeqUninit[uint32](w * h)
  let scale = uint32(65536 div (2 * r + 1))
  for twice in 0 .. 1:
    for down in [false, true]:
      let a = cast[ptr UncheckedArray[uint32]](addr p.px[0])
      let b = cast[ptr UncheckedArray[uint32]](addr other[0])
      let (n, lines, step, next) = if down: (h, w, w, 1) else: (w, h, 1, w)
      parallelFor(lines, proc (lo, hi: int) =
        for l in lo ..< hi:
          let at = l * next
          var c0, c1, c2 = 0'u32
          template take(i: int; sign: untyped) =
            let v = a[at + clamp(i, 0, n - 1) * step]
            c0 = sign(c0, v and 255)
            c1 = sign(c1, (v shr 8) and 255)
            c2 = sign(c2, (v shr 16) and 255)
          for i in -r .. r: take(i, `+`)
          for i in 0 ..< n:
            b[at + i * step] = 0xFF000000'u32 or ((c2 * scale + 32768) shr 16) shl 16 or ((c1 * scale + 32768) shr 16) shl 8 or
                               ((c0 * scale + 32768) shr 16)
            take(i + r + 1, `+`)
            take(i - r, `-`))
      swap(p.px, other)

proc sampled(p: ptr UncheckedArray[uint32]; w, h: int; x, y: float): uint32 {.inline.} =
  ## The color at `x`, `y`, between its four pixels.
  let fx = clamp(x - 0.5, 0.0, float(w - 1))
  let fy = clamp(y - 0.5, 0.0, float(h - 1))
  let (ix, iy) = (int(fx), int(fy))
  let (tx, ty) = (uint32((fx - float(ix)) * 256), uint32((fy - float(iy)) * 256))
  let (right, under) = (min(ix + 1, w - 1), min(iy + 1, h - 1) * w)
  mix(mix(p[iy * w + ix], p[iy * w + right], tx), mix(p[under + ix], p[under + right], tx), ty)

proc shoot*(pic: Bitmap; v: View; ground: Color; at = (0.5, 0.5); focus = (-1.0, -1.0); depth = 0.0; fog = 0.0; radius = 0.0;
            bezel = 0.0; shadow = 0.35): Bitmap =
  ## The film's page, with `pic` on it as the camera sees it, lying on `ground`.
  ##
  ## `at`: where on the page the point the camera looks at is, 0 to 1 (words beside it: move it over).
  ## `focus`: the point of the picture that is sharp (not given: the one looked at); `depth`: how far out
  ## of focus the page's far edge is, in pixels (20 to 40; 0: all sharp); `fog`: how much of it goes into
  ## the ground there, 0 to 1. `radius`: the picture's corners, in its pixels; `bezel`: a device's edge
  ## round it, in its pixels.
  let
    (pw, ph) = (float(pic.w), float(pic.h))
    fit = min(float(W) / pw, float(H) / ph) * v.zoom
    (ca, sa) = (cos(degToRad(v.turn)), sin(degToRad(v.turn)))
    lean = cos(degToRad(v.tilt))
    (ox, oy) = (at[0] * float(W), at[1] * float(H))
    back = argb(ground)
    edge = argb(color(18, 19, 24))
  result = newBitmap(W, H)
  # (small in the film: read from a smaller copy, or its lines would shimmer as it moves)
  var copies: seq[Plane]
  var (src, sw, sh) = (cast[ptr UncheckedArray[uint32]](addr pic.px[0]), pic.w, pic.h)
  while fit * pw / float(sw) < 0.62 and min(sw, sh) > 64:
    copies.add half(src, sw, sh)
    (src, sw, sh) = (cast[ptr UncheckedArray[uint32]](addr copies[^1].px[0]), copies[^1].w, copies[^1].h)
  let (kx, ky) = (float(sw) / pw, float(sh) / ph)
  let to = cast[ptr UncheckedArray[uint32]](addr result.px[0])
  let (bw, bh) = (W, H)
  let outer = radius + bezel
  parallelFor(H, proc (lo, hi: int) {.closure.} =
    template from0(x, y, r, grown: float): float =
      # (how far outside the round-cornered picture, grown by `grown`; less than 0 inside)
      let qx = abs(x - pw / 2) - (pw / 2 + grown - r)
      let qy = abs(y - ph / 2) - (ph / 2 + grown - r)
      (if qx > 0 and qy > 0: sqrt(qx * qx + qy * qy) else: max(qx, qy)) - r
    for y in lo ..< hi:
      let b = (float(y) + 0.5 - oy) / (fit * lean)
      for x in 0 ..< bw:
        let a = (float(x) + 0.5 - ox) / fit
        let u = v.x * pw + a * ca + b * sa
        let w = v.y * ph - a * sa + b * ca
        let d = from0(u, w, outer, bezel) * fit
        var c = back
        if d > -1 and shadow > 0:
          # (the shade falls down the page)
          let s = from0(u - sa * 34 / fit, w - ca * 34 / fit, outer, bezel) * fit
          let t = clamp(0.5 - s / 90, 0.0, 1.0)
          if t > 0: c = mix(back, 0xFF000000'u32, uint32(t * t * (3 - 2 * t) * shadow * 256))
        if d < 1:
          var ink = edge
          let e = if bezel > 0: from0(u, w, radius, 0) * fit else: d
          if e < 1:
            ink = sampled(src, sw, sh, u * kx, w * ky)
            if bezel > 0 and e > -1: ink = mix(edge, ink, uint32(clamp(0.5 - e, 0.0, 1.0) * 256))
          c = if d <= -1: ink else: mix(c, ink, uint32(clamp(0.5 - d, 0.0, 1.0) * 256))
        to[y * bw + x] = c or 0xFF000000'u32)
  if depth > 0:
    # what is not at the focus's distance: three copies, each further out of focus, mixed line by line
    let f = if focus[0] < 0: (v.x, v.y) else: focus
    let (du, dw) = ((f[0] - v.x) * pw, (f[1] - v.y) * ph)
    let sharpY = oy + (du * sa + dw * ca) * fit * lean
    var b1 = half(to, W, H)
    var b2 = half(cast[ptr UncheckedArray[uint32]](addr b1.px[0]), b1.w, b1.h)
    var b3 = b2
    soften(b1, 2)
    soften(b2, 3)
    soften(b3, 8)
    let (p1, p2, p3) = (cast[ptr UncheckedArray[uint32]](addr b1.px[0]), cast[ptr UncheckedArray[uint32]](addr b2.px[0]),
                        cast[ptr UncheckedArray[uint32]](addr b3.px[0]))
    let (w1, h1, w2, h2) = (b1.w, b1.h, b2.w, b2.h)
    parallelFor(H, proc (lo, hi: int) {.closure.} =
      for y in lo ..< hi:
        let away = max(0.0, abs(float(y) - sharpY) / float(bh) - 0.07)
        let r = min(depth * away * 2.0, 26.0)
        if r < 0.15: continue
        let veil = uint32(clamp((away - 0.12) * 2.6, 0.0, 1.0) * fog * 256)
        for x in 0 ..< bw:
          let (fx, fy) = (float(x) + 0.5, float(y) + 0.5)
          let i = y * bw + x
          var c =
            if r < 4: mix(to[i], sampled(p1, w1, h1, fx / 2, fy / 2), uint32(r / 4 * 256))
            elif r < 11: mix(sampled(p1, w1, h1, fx / 2, fy / 2), sampled(p2, w2, h2, fx / 4, fy / 4), uint32((r - 4) / 7 * 256))
            else: mix(sampled(p2, w2, h2, fx / 4, fy / 4), sampled(p3, w2, h2, fx / 4, fy / 4), uint32((r - 11) / 15 * 256))
          if veil > 0: c = mix(c, back, veil)
          to[i] = c or 0xFF000000'u32)
  result.opaque = true
  changed(result)

# ---- pictures from elsewhere ----------------------------------------------------------------------

type Reel = ref object
  p: Process
  at: int                         # the frame `pic` is
  ended: bool
  pic: Bitmap

var
  reels: Table[string, Reel]
  stills: Table[string, Bitmap]

template beside*(file: string): string =
  ## A file's place, from the folder the film's own code is in: `picture(beside"app.png")`.
  instantiationInfo(fullPaths = true).filename.parentDir / file

proc picture*(file: string): Bitmap =
  ## A picture's file (PNG, JPEG, WebP), read once.
  if file notin stills:
    let b = try: pictureFromBytes(readFile(file)) except IOError: nil
    if b == nil: quit("no picture can be read from " & file)
    stills[file] = b
  stills[file]

proc footage*(file: string; f: int): Bitmap =
  ## Frame `f` of a recording -- an app's (record.sh), a phone's screen --, 30 to the second whatever it
  ## was made at; its last one from there on.
  let f = max(0, f)
  var r = reels.getOrDefault(file)
  if r == nil or f < r.at:
    if not fileExists(file): quit("there is no recording " & file)
    if findExe("ffmpeg").len == 0: quit("ffmpeg is not installed: it reads " & file)
    if r == nil:
      let (said, code) = execCmdEx("ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of csv=p=0:s=x " & quoteShell(file))
      let size = said.strip.split('x')
      if code != 0 or size.len < 2: quit("ffprobe cannot read " & file & ": " & said)
      r = Reel(pic: newBitmap(parseInt(size[0]), parseInt(size[1].strip(chars = {'0' .. '9'}, leading = false, trailing = false))))
      r.pic.opaque = true
      reels[file] = r
    else:
      r.p.terminate()
      r.p.close()
    r.at = f - 1
    r.ended = false
    r.p = startProcess("ffmpeg", args = ["-loglevel", "error", "-ss", $(f / Fps), "-i", file, "-vf", "fps=" & $Fps, "-f", "rawvideo", "-pix_fmt",
                                         "bgra", "-"], options = {poUsePath})
  while r.at < f and not r.ended:
    var got = 0
    let want = r.pic.px.len * 4
    while got < want:
      let n = r.p.outputStream.readData(cast[pointer](cast[int](addr r.pic.px[0]) + got), want - got)
      if n <= 0: break
      got += n
    if got < want: r.ended = true
    inc r.at
  r.at = f
  changed(r.pic)
  r.pic

# ---- a hand that uses the app ---------------------------------------------------------------------

proc send*(kind: EventKind; x, y: int; clicks = 1; wheel = 0) =
  ## The mouse in the window drawn next: moved, pressed, let go (`x`, `y` its pixels), its wheel turned.
  var e = Event(kind: kind, x: x, y: y, button: LeftButton, clicks: clicks, fromMouse: aMouse)
  if kind == MouseWheelEvent:
    e = Event(kind: kind, y: wheel, fromMouse: true)   # (in notches: three rows each)
  headlessInput(e)

proc typeText*(s: string) =
  ## `s` typed into what has the keys.
  for r in s.runes:
    var e = Event(kind: TextInputEvent)
    for i, c in $r: e.text[i] = c
    headlessInput(e)

# ---- time -----------------------------------------------------------------------------------------

proc span*(f, a, b: float): float = clamp((f - a) / max(0.001, b - a), 0.0, 1.0)
  ## 0 before frame `a`, 1 after `b`, between them the way there: put it in one of these.
proc outExpo*(t: float): float = (if t >= 1: 1.0 else: 1 - pow(2, -10 * t))
proc outCubic*(t: float): float = 1 - pow(1 - t, 3)
proc inOut*(t: float): float = (if t < 0.5: 4 * t * t * t else: 1 - pow(-2 * t + 2, 3) / 2)
proc springy*(t: float; bounce = 0.35): float =
  ## 0 to 1 in about a second of `t`, past it once or twice on the way.
  if t <= 0: 0.0 else: 1 - exp(-7 * t) * cos(t * (4 + 14 * bounce))
proc lerp*(a, b, t: float): float = a + (b - a) * t
proc fade*(c: Color; a: float): Color = color(c.r, c.g, c.b, uint8(clamp(a, 0.0, 1.0) * 255))

# ---- what it does ---------------------------------------------------------------------------------

type
  StepKind = enum sClick, sWrite, sPoint, sDrag, sTurn, sKey
  Step* = object
    kind: StepKind
    at, over: int
    name, text: string
    dx, dy: float

proc click*(at: int; name: string): Step = Step(kind: sClick, at: at, over: 5, name: name)
  ## At frame `at` the control called `name` is pressed: a button's label, the label before a box.
proc write*(at: int; text: string): Step = Step(kind: sWrite, at: at, over: text.runeLen * 2, text: text)
  ## From frame `at` on `text` is typed, a letter each two frames.
proc point*(at: int; name: string): Step = Step(kind: sPoint, at: at, name: name)
  ## At frame `at` the pointer is there, and does nothing.
proc drag*(at: int; name: string; dx, dy: float; over = 20): Step =
  ## Pressed at frame `at`, moved by `dx`, `dy` pixels in `over` frames, and let go: a slider, a card, a finger's swipe.
  Step(kind: sDrag, at: at, over: over, name: name, dx: dx, dy: dy)
proc turn*(at: int; name: string; notches: int; each = 5): Step =
  ## The wheel over a control: `notches` down (less than 0: up), one each `each` frames, three rows each.
  Step(kind: sTurn, at: at, over: each, name: name, dy: float(notches))
proc key*(at: int; name: string): Step = Step(kind: sKey, at: at, over: 1, text: name)
  ## A key: "enter", "ctrl+a", "down".

proc stepsIn*(text: string): seq[Step] =
  ## Steps as lines of text, a frame first: `40 click New`, `60 write Milk`, `80 key enter`, `90 turn List | 4`,
  ## `120 drag Volume | 200 0`, `150 point Save`.
  for l in text.splitLines:
    if l.strip.len == 0 or l.startsWith("#"): continue
    let p = l.strip.split(' ', 2)
    let more = if p.len > 2: p[2].split('|') else: @[""]
    try:
      let at = parseInt(p[0])
      let n = if more.len > 1: more[1].splitWhitespace.mapIt(parseFloat(it)) else: @[]
      let name = more[0].strip
      result.add case p[1]
                 of "click": click(at, name)
                 of "write": write(at, p[2])
                 of "key": key(at, name)
                 of "point": point(at, name)
                 of "turn": turn(at, name, int(n[0]), if n.len > 1: int(n[1]) else: 5)
                 of "drag": drag(at, name, n[0], n[1], if n.len > 2: int(n[2]) else: 20)
                 else: raise newException(ValueError, "")
    except ValueError, IndexDefect: quit("not a step: " & l)

var
  handAt, handFrom: tuple[x, y: float]

proc nodeNamed(name: string): AccessNode =
  let i = findNode(nodes, name)
  if i < 0: quit("no control is called \"" & name & "\" here. There are: " &
                 nodes.filterIt(it.name.len > 0).mapIt(it.name).deduplicate.join(", "))
  nodes[i]

proc placeOf*(name: string): Rect =
  ## Where the control called `name` is, in the window drawn last.
  let n = nodeNamed(name)
  rect(int(n.x), int(n.y), int(n.w), int(n.h))

proc whereIs*(name: string): tuple[x, y: float] =
  ## The middle of the control called `name` in the window drawn last.
  let n = nodeNamed(name)
  (float(n.x) + n.w / 2, float(n.y) + n.h / 2)

proc press(keys: string) =
  var e = Event(kind: KeyDownEvent, hasMods: true)
  if not parseKey(keys, e.key, e.mods): quit("there is no key \"" & keys & "\"")
  headlessInput(e)
  headlessInput(Event(kind: KeyUpEvent, key: e.key, hasMods: true))

proc hand*(f: int; w, h: int; steps: openArray[Step]): tuple[x, y: float; down: bool] =
  ## Uses the window drawn next, `w` by `h`, as a person would: call it each frame of the scene,
  ## before the window. Gives where the pointer is in the window, for `pointer` or `fingertip` to draw it.
  if f == 0: handAt = (float(w) * 0.7, float(h + 60))
  for s in steps:
    let g = f - s.at
    case s.kind
    of sWrite:
      if g mod 2 == 0 and g div 2 in 0 ..< s.text.runeLen: typeText($s.text.runeAtPos(g div 2))
    of sKey:
      if g == 0: press(s.text)
    else:
      if g == -16: handFrom = handAt
      if g in -16 .. 0:
        let to = whereIs(s.name)
        let t = inOut(span(float(g), -16, -2))
        handAt = (lerp(handFrom.x, to.x, t), lerp(handFrom.y, to.y, t))
      case s.kind
      of sClick, sDrag:
        if g == 0:
          send(MouseDownEvent, int(handAt.x), int(handAt.y))
          handFrom = handAt
        if s.kind == sDrag and g in 1 .. s.over:
          let t = inOut(g / s.over)
          handAt = (handFrom.x + s.dx * t, handFrom.y + s.dy * t)
        if g == s.over: send(MouseUpEvent, int(handAt.x), int(handAt.y))
        result.down = result.down or g in 0 ..< s.over
      of sTurn:
        if g >= 0 and g mod s.over == 0 and g div s.over < abs(int(s.dy)): send(MouseWheelEvent, 0, 0, wheel = (if s.dy > 0: -1 else: 1))
      else: discard
  send(MouseMoveEvent, int(handAt.x), int(handAt.y))
  (result.x, result.y) = (handAt.x, handAt.y)

# ---- an app filmed as it runs ---------------------------------------------------------------------

type Take = object
  p: Process
  steps: seq[Step]
  f, frames, w, h: int            # the frame that is shown (-1: the app is coming up); how many
  start: int                      # the clock at the first
  began, warm: float
  file: string

var
  take: Take
  takeScreen: ScreenLayout
  takePoll: proc (e: var Event; flags: set[InputFlag]): bool {.nimcall.}

proc frameGone() =
  nodes = accessLast
  if take.f >= 0: take.p.inputStream.writeData(addr headlessPixels[0], take.w * take.h * 4)
  inc take.f
  if take.f >= take.frames:
    take.p.inputStream.close()
    let why = take.p.outputStream.readAll()
    let code = take.p.waitForExit()
    if code != 0: echo "ffmpeg: ", why
    else: echo take.file, ": ", take.frames, " frames, ", take.w, " x ", take.h
    quit(code)
  discard hand(take.f, take.w, take.h, take.steps)
  # (never faster than life: what the app does in its threads takes the time it takes)
  let ahead = take.warm + take.f / Fps - (epochTime() - take.began)
  if ahead > 0: os.sleep int(ahead * 1000)

proc recording*(file: string; w, h, frames: int; steps: openArray[Step] = []; scale = 100; dense = 1; touch = false; warm = 2.0; snap = 16) =
  ## The app that starts after this is filmed: its window kept in memory, `w` by `h`, `frames` frames of it
  ## written to `file` at exactly 30 to the second, while the hand does `steps` in it; then the program ends.
  ## (STEPS=steps.txt and FRAMES=300 in the environment take the place of `steps` and `frames`: to try others
  ## without building again.)
  ## `scale`: its controls larger, in percent; `dense`: a phone's or a tablet's screen, 2 or 3 pixels to each of
  ## a computer's (`w` and `h` are the screen's own).
  ## `warm`: the seconds it has first, to come up and read its files. `snap`: smaller is finer and larger (crf).
  ##
  ## For a whole app, its own `app` line and all, in a file beside it (`studio` by its name: the app has names
  ## of its own):
  ##
  ## .. code-block:: nim
  ##   from studio import nil
  ##   studio.recording("notes.mp4", 1600, 1000, 240, [studio.click(40, "New"), studio.write(60, "Milk")])
  ##   include notes
  if findExe("ffmpeg").len == 0: quit("ffmpeg is not installed: it packs the recording")
  useHeadless(w, h)
  systemFontOff = false
  accessKeep = true
  aMouse = not touch
  if touch: putEnv("RETRO_TOUCH", "1")
  if scale != 100: putEnv("RETRO_SCALE", $scale)
  takeScreen = ScreenLayout(width: w, height: h, scaleX: 1, scaleY: 1, uiScale: dense * 100, touch: touch)
  windowRelays.createWindow = proc (l: var ScreenLayout; icon: pointer; iconLen: int) = l = takeScreen
  windowRelays.getWindowLayout = proc (): ScreenLayout = takeScreen
  let to = startProcess("ffmpeg", args = ["-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "bgra", "-s", $w & "x" & $h, "-r", $Fps, "-i",
    "-", "-vf", "scale=out_color_matrix=bt709:out_range=tv,format=yuv444p", "-c:v", "libx264", "-preset", "slow", "-crf", $snap, "-g", "60",
    "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-color_range", "tv", file],
    options = {poUsePath, poStdErrToStdOut})
  let steps = if getEnv("STEPS").len > 0: stepsIn(readFile(getEnv("STEPS"))) else: @steps
  let frames = if getEnv("FRAMES").len > 0: parseInt(getEnv("FRAMES")) else: frames
  take = Take(p: to, steps: steps, f: -1, frames: frames, w: w, h: h, began: epochTime(), warm: warm, file: file)
  takePoll = inputRelays.pollEvent
  inputRelays.getTicks = proc (): int = clock
  inputRelays.waitEvent = proc (e: var Event; t: int; fl: set[InputFlag]): bool =
    if takePoll(e, fl): return true
    if epochTime() - take.began < take.warm:
      os.sleep clamp(t, 1, 8)
      clock = 1000 + int((epochTime() - take.began) * 1000)
      return takePoll(e, fl)
    if take.start == 0: take.start = clock
    let next = take.start + (take.f + 1) * 1000 div Fps
    if t < 0 or clock + t >= next:
      clock = max(clock, next)
      frameGone()
    else: clock += max(1, t)
    takePoll(e, fl)

# ---- type -----------------------------------------------------------------------------------------

proc face*(px: float; bold = true; mono = false): TextStyle = style(bold = bold, mono = mono, size = px / 12)

proc tighter(s: string; px: float; mono: bool): float =
  ## How much closer the letters of large type stand, in pixels: none under 44, all of it from 84.
  if mono or s.anyIt(it > '\x7f'): 0.0       # (Arabic joins, an accent is two bytes: drawn whole)
  else: px * 0.028 * clamp((px - 44) / 40, 0.0, 1.0)

proc widthOf*(s: string; px: float; bold = true; mono = false): int =
  textWidth(s, face(px, bold, mono)) - int(tighter(s, px, mono) * float(max(0, s.len - 1)))

type Said = object                # words on the page, for `check`
  first, last, x0, x1, y0, y1: int
  px: float

var
  noting = false                  # `check` is looking
  noteAt = ("", 0)                # the scene, and its frame
  said: OrderedTable[(string, string), Said]

proc note(x, y: int; s: string; px: float; wide: int) =
  let k = (noteAt[0], s)
  var w = said.getOrDefault(k, Said(first: noteAt[1], x0: x, x1: x + wide, y0: y, y1: y + int(px * 1.2), px: px))
  w.last = noteAt[1]
  (w.x0, w.x1) = (min(w.x0, x), max(w.x1, x + wide))
  (w.y0, w.y1) = (min(w.y0, y), max(w.y1, y + int(px * 1.2)))
  said[k] = w

proc say*(x, y: int; s: string; px: float; c: Color; bold = true; mono = false) =
  ## Words `px` high; large ones set tighter, as type that size is.
  let st = face(px, bold, mono)
  if noting and onSheet and s.len > 0: note(x, y, s, px, widthOf(s, px, bold, mono))
  let less = tighter(s, px, mono)
  if less == 0:
    text(x, y, s, c, st)
    return
  for i in 0 .. s.high:
    text(x + textWidth(s[0 ..< i], st) - int(less * float(i)), y, $s[i], c, st)

proc rise*(x, y: int; s: string; px: float; c: Color; f, at: float; until = 1e9; bold = true; mono = false) =
  ## A line that comes up from behind an edge at `at`, and goes on up past it at `until`.
  if f < at or f > until + 8: return
  if noting and onSheet: note(x, y, s, px, widthOf(s, px, bold, mono))
  let looking = noting
  noting = false                  # (noted where it comes to rest)
  defer: noting = looking
  let h = lineHeight(face(px, bold, mono))
  var dy = (1 - outExpo(span(f, at, at + 16))) * float(h)
  if f > until: dy = -pow(span(f, until, until + 8), 2) * float(h)
  pushClip(rect(0, y, W, h))
  say(x, y + int(dy), s, px, c, bold, mono)
  popClip()

proc pointer*(x, y: float; down = false) =
  ## The arrow of 3.1, its tip at `x`, `y`.
  const pts = [(0.0, 0.0), (0.0, 16.0), (3.8, 12.4), (6.4, 18.6), (9.0, 17.5), (6.4, 11.5), (11.6, 11.5)]
  let k = if down: 2.1 else: 2.4
  var o, p: seq[(float, float)]
  for (a, b) in pts:
    p.add (x + a * k, y + b * k)
  for (a, b) in [(-1.0, -2.6), (-1.0, 18.6), (3.5, 14.6), (5.9, 20.4), (10.7, 18.4), (8.2, 12.7), (14.2, 12.7)]:
    o.add (x + a * k, y + b * k)
  polygon(o, color(0, 0, 0))
  polygon(p, color(255, 255, 255))

proc fingertip*(x, y: float; down = false) =
  ## A finger on a touch screen, in the pointer's place.
  let r = if down: 30.0 else: 38.0
  proc round(r: float; c: Color) = roundRect(rect(int(x - r), int(y - r), int(2 * r), int(2 * r)), r, c)
  round(r + 3, color(0, 0, 0, 60))
  round(r, if down: color(255, 255, 255, 190) else: color(255, 255, 255, 110))

proc shadowed*(r: Rect; radius: float; strength = 0.35) =
  softRoundRect(rect(r.x, r.y + 26, r.w, r.h), radius + 10, 70, fade(color(0, 0, 0), strength))

proc riseMid*(y: int; s: string; px: float; c: Color; f, at: float; until = 1e9; bold = true; mono = false) =
  ## `rise` in the middle of the page.
  rise((W - widthOf(s, px, bold, mono)) div 2, y, s, px, c, f, at, until, bold, mono)

proc typed*(s: string; f, at: int; each = 2): string =
  ## As much of `s` as is typed by frame `f`, a letter each `each` frames.
  let n = clamp((f - at) div max(1, each), 0, s.runeLen)
  for i, r in s.runes.toSeq:
    if i < n: result.add $r

proc counted*(f, at, over: int; a, b: float): int =
  ## A number on its way from `a` to `b`, in `over` frames.
  int(round(lerp(a, b, outCubic(span(float(f), float(at), float(at + over))))))

proc veil*(c: Color; a: float) =
  ## The whole page under a color: a cut that comes up out of it is `veil(ground, 1 - outCubic(span(f, 0, 13)))`.
  if a > 0.004: fill(rect(0, 0, W, H), fade(c, a))

proc lit*(r: Rect; f, at: float; until = 1e9; dark = 0.6) =
  ## The page goes dark but for `r` (a control's: `placeOf`, moved to where its window is).
  let a = dark * outCubic(span(f, at, at + 10)) * (1 - span(f, until, until + 8))
  if a > 0.004:
    let c = fade(color(0, 0, 0), a)
    fill(rect(0, 0, W, r.y), c)
    fill(rect(0, r.y + r.h, W, H - r.y - r.h), c)
    fill(rect(0, r.y, r.x, r.h), c)
    fill(rect(r.x + r.w, r.y, W - r.x - r.w, r.h), c)

proc callout*(r: Rect; words: string; c: Color; f, at: float; until = 1e9; px = 44.0) =
  ## A line drawn round `r`, and words over it (under it, at the page's top).
  if f < at or f > until + 8: return
  let t = outExpo(span(f, at, at + 14)) * (1 - span(f, until, until + 8))
  let o = rect(r.x - 10, r.y - 10, r.w + 20, r.h + 20)
  let (w, h) = (int(float(o.w) * t), int(float(o.h) * t))
  fill(rect(o.x, o.y, w, 6), c)
  fill(rect(o.x + o.w - w, o.y + o.h - 6, w, 6), c)
  fill(rect(o.x, o.y + o.h - h, 6, h), c)
  fill(rect(o.x + o.w - 6, o.y, 6, h), c)
  let above = o.y - int(px * 1.5)
  rise(clamp(o.x, 40, max(40, W - 40 - widthOf(words, px))), (if above > 40: above else: o.y + o.h + 14), words, px, c, f, at + 4, until)

proc caption*(words: string; f, at, until: float; px = 46.0) =
  ## What is said, at the foot of the page: most people watch with the sound off.
  let a = outCubic(span(f, at, at + 6)) * (1 - span(f, until - 6, until))
  if a <= 0: return
  let w = widthOf(words, px, false)
  let y = H - (if tall: 420 else: 130)
  roundRect(rect((W - w) div 2 - 34, y - 16, w + 68, int(px * 1.25) + 32), 22, fade(color(12, 13, 18), a * 0.86))
  say((W - w) div 2, y, words, px, fade(color(255, 255, 255), a), bold = false)

# ---- the sound ------------------------------------------------------------------------------------

type
  Tone* = enum tSquare, tPulse, tTri, tSaw, tSine, tBell, tGlass
  Bus = object
    l, r: seq[float32]

var
  dry, wet, drums: Bus            # the notes, what goes to the room, and what is struck
  duck: seq[float32]              # how far the notes step back as the kick comes

proc freq*(midi: float): float = 440 * pow(2, (midi - 69) / 12)

proc blep(ph, step: float): float =
  ## (the corner of a square or a saw, rounded: no harmonics above what the ear is given)
  if ph < step: (let x = ph / step; x + x - x * x - 1)
  elif ph > 1 - step: (let x = (ph - 1) / step; x * x + x + x + 1)
  else: 0.0

proc play*(at, len, midi, amp: float; tone = tSquare; cut = 4000.0; cutTo = 0.0; attack = 0.004; decay = 0.25;
          sustain = 0.0; release = 0.08; pan = 0.0; room = 0.25; detune = 0.0) =
  ## A note: `at` and `len` in beats.
  let start = int(at * 0.5 * Rate)
  let hold = len * 0.5
  let n = int((hold + release * 4) * Rate)
  let f = freq(midi + detune)
  let step = f / Rate
  var ph = 0.0
  var lo, band = 0.0
  let gl = cos((pan + 1) * PI / 4)
  let gr = sin((pan + 1) * PI / 4)
  for i in 0 ..< n:
    let j = start + i
    if j >= dry.l.len: break
    let t = i / Rate
    var env = if t < attack: t / attack else: sustain + (1 - sustain) * exp(-(t - attack) / decay)
    if t > hold: env *= exp(-(t - hold) / release)
    var x = case tone
            of tSquare: (if ph < 0.5: 1.0 else: -1.0) + blep(ph, step) - blep((ph + 0.5) mod 1, step)
            of tPulse: (if ph < 0.25: 1.0 else: -1.0) + blep(ph, step) - blep((ph + 0.75) mod 1, step) + 0.5
            of tTri: 4 * abs(ph - 0.5) - 1
            of tSaw: 2 * ph - 1 - blep(ph, step)
            of tSine: sin(2 * PI * ph)
            of tBell: sin(2 * PI * ph + 2.4 * exp(-t / 0.18) * sin(2 * PI * 3.0 * f * t))
            of tGlass: sin(2 * PI * ph + 1.3 * exp(-t / 0.5) * sin(2 * PI * 5.01 * f * t)) * 0.8 + 0.2 * sin(4 * PI * ph)
    ph += step
    if ph >= 1: ph -= 1
    if tone in {tSquare, tPulse, tSaw}:
      let c = if cutTo > 0: cutTo + (cut - cutTo) * exp(-t / 0.14) else: cut
      let k = 2 * sin(PI * min(c, 9000) / Rate / 2)
      for twice in 0 .. 1:
        lo += k * band
        band += k * (x - lo - 0.9 * band)
      x = lo
    let v = x * env * amp
    dry.l[j] += float32(v * gl)
    dry.r[j] += float32(v * gr)
    wet.l[j] += float32(v * gl * room)
    wet.r[j] += float32(v * gr * room)

proc noise*(atSec, len, amp: float; low, high: float; lowTo = 0.0; highTo = 0.0; attack = 0.001; decay = 0.05; pan = 0.0;
           room = 0.1; seed = 7) =
  ## Air: hats, claps, keys, a wipe going by -- noise between two pitches that may move.
  var rnd = initRand(seed * 7919 + int(atSec * 1000))
  let start = int(atSec * Rate)
  let n = int(len * Rate)
  var a, b, c = 0.0
  for i in 0 ..< n:
    let j = start + i
    if j < 0 or j >= drums.l.len: continue
    let t = i / Rate
    let u = i / n
    let h = if highTo > 0: high * pow(highTo / high, u) else: high
    let l = if lowTo > 0: low * pow(lowTo / low, u) else: low
    let x = rnd.rand(2.0) - 1
    a += (1 - exp(-2 * PI * h / Rate)) * (x - a)
    c += (1 - exp(-2 * PI * h / Rate)) * (a - c)
    b += (1 - exp(-2 * PI * l / Rate)) * (c - b)
    let env = (if t < attack: t / attack else: exp(-(t - attack) / decay)) * min(1.0, float(n - i) / 200)
    let v = (c - b) * env * amp
    let p = pan + (if attack > 0.05: 0.8 * (0.5 - u) else: 0.0)
    drums.l[j] += float32(v * (1 - max(0.0, p)))
    drums.r[j] += float32(v * (1 + min(0.0, p)))
    wet.l[j] += float32(v * room)
    wet.r[j] += float32(v * room)

proc thump*(atSec, amp: float; hi = 130.0; low = 46.0; decay = 0.16; ducks = true) =
  let start = int(atSec * Rate)
  var ph = 0.0
  for i in 0 ..< int(decay * 5 * Rate):
    let j = start + i
    if j >= drums.l.len: break
    let t = i / Rate
    ph += (low + (hi - low) * exp(-t / 0.028)) / Rate
    let v = sin(2 * PI * ph) * exp(-t / decay) * min(1.0, t / 0.001) * amp
    drums.l[j] += float32(v)
    drums.r[j] += float32(v)
    if ducks and t < 0.3: duck[j] = min(duck[j], float32(0.45 + 0.55 * clamp(t / 0.26, 0.0, 1.0)))

proc sec*(f: int): float = f / Fps

type Cue* = enum                  ## What a person hears when they use a thing.
  cTap                            ## a button, a finger
  cKey                            ## a key
  cTick                           ## a row of a wheel, a step of a slider
  cOpen, cClose                   ## something comes, something goes
  cDone                           ## it worked
  cPage                           ## paper turned
  cSlide                          ## a thing moved over
  cPop                            ## a small thing appears

proc cue*(atSec: float; c: Cue; amp = 1.0; pan = 0.0) =
  ## One sound for one thing that happens. The same thing sounds the same each time; a cut has none.
  let b = atSec * 2                # (`play` counts in beats)
  let seed = int(atSec * 997) + ord(c)
  case c
  of cTap:
    noise(atSec, 0.03, 0.5 * amp, 1500, 6500, decay = 0.005, pan = pan, seed = seed)
    thump(atSec, 0.16 * amp, 260, 150, 0.03, ducks = false)
  of cKey:
    noise(atSec, 0.03, 0.26 * amp, 1300 + float(seed mod 7) * 90, 5200, decay = 0.006, pan = pan, seed = seed)
    noise(atSec + 0.004, 0.05, 0.16 * amp, 180, 620, decay = 0.012, pan = pan, seed = seed + 1)
  of cTick: noise(atSec, 0.015, 0.2 * amp, 2600, 9000, decay = 0.004, pan = pan, seed = seed)
  of cOpen, cClose:
    let up = if c == cOpen: [74, 81] else: [81, 74]
    for i, m in up: play(b + float(i) * 0.13, 0.5, float(m), 0.09 * amp, tTri, decay = 0.16, pan = pan, room = 0.5)
  of cDone:
    for i, m in [78, 81, 86]: play(b + float(i) * 0.16, 0.9, float(m), 0.10 * amp, tBell, decay = 0.35, pan = pan, room = 0.6)
  of cPage: noise(atSec - 0.05, 0.36, 0.3 * amp, 900, 2600, 2200, 7800, attack = 0.13, decay = 0.1, pan = pan, room = 0.2, seed = seed)
  of cSlide: noise(atSec - 0.1, 0.34, 0.22 * amp, 300, 900, 500, 4200, attack = 0.15, decay = 0.1, pan = pan, room = 0.25, seed = seed)
  of cPop: play(b, 0.25, 86, 0.12 * amp, tSine, attack = 0.002, decay = 0.05, pan = pan, room = 0.35)

proc cues*(start: int; steps: openArray[Step]; amp = 1.0) =
  ## The sounds of what `hand` does, the scene starting at the film's frame `start` (`startOf`).
  for s in steps:
    let t = sec(start + s.at)
    case s.kind
    of sClick: cue(t, cTap, amp, 0.15)
    of sKey: cue(t, cKey, amp)
    of sWrite:
      for i in 0 ..< s.text.runeLen: cue(sec(start + s.at + i * 2), cKey, amp * (0.8 + 0.06 * float(i * 5 mod 7)), -0.15)
    of sDrag:
      cue(t, cTick, amp)
      cue(sec(start + s.at + s.over), cTap, amp * 0.5)
    of sTurn:
      for i in 0 ..< abs(int(s.dy)): cue(sec(start + s.at + i * s.over), cTick, amp)
    of sPoint: discard

proc roomOf(b: Bus): Bus =
  ## A small hall: eight combs and four all-passes a side, and an echo of three sixteenths.
  let n = b.l.len
  result = Bus(l: newSeq[float32](n), r: newSeq[float32](n))
  for side in 0 .. 1:
    let src = if side == 0: b.l else: b.r
    let other = if side == 0: b.r else: b.l
    var x = newSeq[float32](n)
    let echo = int(0.375 * Rate)
    for i in 0 ..< n:
      x[i] = src[i]
      if i >= echo: x[i] += 0.42 * other[i - echo]
      if i >= 2 * echo: x[i] += 0.18 * src[i - 2 * echo]
    var y = newSeq[float32](n)
    for d in [1116, 1188, 1277, 1356, 1422, 1491, 1557, 1617]:
      let k = d + side * 23
      var line = newSeq[float32](k)
      var damp = 0'f32
      for i in 0 ..< n:
        let o = line[i mod k]
        damp = o * 0.72 + damp * 0.28
        line[i mod k] = x[i] * 0.03 + damp * 0.82
        y[i] += o
    for d in [556, 441, 341, 225]:
      let k = d + side * 23
      var line = newSeq[float32](k)
      for i in 0 ..< n:
        let o = line[i mod k]
        let v = y[i] + o * 0.5
        line[i mod k] = v
        y[i] = o - v * 0.5
    for i in 0 ..< n:
      let e = (if i >= echo: 0.34'f32 * other[i - echo] else: 0'f32) + (if i >= 2 * echo: 0.14'f32 * src[i - 2 * echo] else: 0'f32)
      if side == 0: result.l[i] = y[i] + e else: result.r[i] = y[i] + e

proc startSound*(seconds: float) =
  ## Silence, `seconds` long, to `play`, `noise` and `thump` into.
  for b in [addr dry, addr wet, addr drums]:
    b.l = newSeq[float32](int(seconds * Rate))
    b.r = newSeq[float32](int(seconds * Rate))
  duck = newSeq[float32](dry.l.len)
  for d in duck.mitems: d = 1

proc endSound*(fade = 1.2): string =
  ## What was played, as a WAV file's bytes: the notes under the kick, the room behind, a soft ceiling.
  let n = dry.l.len
  let hall = roomOf(wet)
  proc num(v, bytes: int): string =
    for k in 0 ..< bytes: result.add char((v shr (8 * k)) and 255)
  result = "RIFF" & num(36 + n * 4, 4) & "WAVEfmt " & num(16, 4) & num(1, 2) & num(2, 2) & num(Rate, 4) &
           num(Rate * 4, 4) & num(4, 2) & num(16, 2) & "data" & num(n * 4, 4)
  for i in 0 ..< n:
    let out1 = min(1.0, float(n - i) / (fade * Rate))
    let l = (float(dry.l[i]) + 0.8 * float(hall.l[i])) * float(duck[i]) + 0.8 * float(drums.l[i])
    let r = (float(dry.r[i]) + 0.8 * float(hall.r[i])) * float(duck[i]) + 0.8 * float(drums.r[i])
    for v in [l, r]:
      let x = int(tanh(v * 1.5) * 0.94 * out1 * 32767)
      result.add char(x and 255)
      result.add char((x shr 8) and 255)

# ---- the film -------------------------------------------------------------------------------------

proc frames*(scenes: openArray[Scene]): int =
  for s in scenes: result += s.beats * Beat

proc startOf*(scenes: openArray[Scene]; name: string): int =
  ## The film's frame the scene called `name` starts at.
  for s in scenes:
    if s.name == name: return
    result += s.beats * Beat
  quit("no scene is named " & name)

proc contact(scenes: seq[Scene]; to: string) =
  ## Three frames of each scene, side by side.
  const Gap = 16
  let perScene = [0.2, 0.55, 0.9]
  var cells: seq[tuple[pic: Bitmap; words: string]]
  var start = 0
  for s in scenes:
    let n = s.beats * Beat
    let want = perScene.mapIt(int(it * float(n)))
    for f in 0 .. want[^1]:
      clock = 1000 + (start + f) * 1000 div Fps
      let b = s.draw(f)
      if f in want:
        let p = half(cast[ptr UncheckedArray[uint32]](addr b.px[0]), b.w, b.h)
        let q = half(cast[ptr UncheckedArray[uint32]](unsafeAddr p.px[0]), p.w, p.h)
        let c = newBitmap(q.w, q.h)
        c.px = q.px
        c.opaque = true
        cells.add (c, s.name & "  " & $(start + f))
    start += n
  let (cw, ch) = (cells[0].pic.w, cells[0].pic.h)
  let across = if scenes.len > 5 or tall: 6 else: 3
  let b = pass(across * (cw + Gap) + Gap, (cells.len + across - 1) div across * (ch + 44 + Gap) + Gap, lookClassic, Classic, 100, proc () =
    fill(rect(0, 0, 99999, 99999), color(40, 42, 50))
    for i, c in cells:
      let (x, y) = (Gap + i mod across * (cw + Gap), Gap + i div across * (ch + 44 + Gap))
      drawBitmap(rect(x, y, cw, ch), c.pic)
      text(x, y + ch + 6, c.words, color(255, 255, 255), face(28, false)))
  if not savePng(b, to): quit("could not write " & to)
  echo to

proc check(scenes: seq[Scene]; sound: proc (): string) =
  ## Draws it all and says what a viewer would trip over: words off the page, too small, gone too soon; silence.
  var found: seq[string]
  noting = true
  var start = 0
  for s in scenes:
    for f in 0 ..< s.beats * Beat:
      noteAt = (s.name, f)
      clock = 1000 + (start + f) * 1000 div Fps
      let b = s.draw(f)
      if b.w != W or b.h != H: quit(s.name & ", frame " & $f & ": " & $b.w & " x " & $b.h & ", not the film's size")
    start += s.beats * Beat
  noting = false
  let least = if tall: 34.0 else: 30.0
  # (a number that counts, a line that is typed: one line that changes, there from its first to its last)
  proc bare(s: string): string = s.filterIt(it notin {'0' .. '9', ',', '.'}).join
  var lines: seq[tuple[k: (string, string); w: Said]]
  for (k, w) in said.pairs:
    var same = false
    for l in lines.mitems:
      if l.k[0] == k[0] and w.first in l.w.last .. l.w.last + 2 and (bare(k[1]) == bare(l.k[1]) or
         (w.px == l.w.px and abs(w.y0 - l.w.y0) < 4 and k[1].startsWith(l.k[1].strip))):
        l.k = k
        l.w.last = w.last
        (l.w.x0, l.w.x1) = (min(l.w.x0, w.x0), max(l.w.x1, w.x1))
        same = true
        break
    if not same: lines.add (k, w)
  for (k, w) in lines:
    let here = k[0] & ": \"" & k[1] & "\" "
    let long = w.last - w.first + 1
    let words = k[1].splitWhitespace.len
    if w.x0 < 0 or w.x1 > W or w.y0 < 0 or w.y1 > H: found.add here & "runs off the page (" & $w.x0 & " to " & $w.x1 & " of " & $W & ")"
    elif w.x0 < 30 or w.x1 > W - 30: found.add here & "is nearer than 30 pixels to the page's edge"
    if w.px < least: found.add here & "is " & $int(w.px) & " pixels high: under " & $int(least) & " a phone does not show it"
    if long < 12 + 6 * words: found.add here & "is there for " & $long & " frames: " & $words & " words want " & $(12 + 6 * words)
  if sound != nil:
    let wav = sound()
    let n = (wav.len - 44) div 4
    if n < start * Rate div Fps: found.add "the sound ends " & formatFloat(start / Fps - n / Rate, ffDecimal, 1) & " s before the film"
    var at = 0
    for s in scenes:
      var top = 0
      for i in countup(at * Rate div Fps, min(n, (at + s.beats * Beat) * Rate div Fps) - 1, 7):
        top = max(top, abs(int(cast[int16](uint16(wav[44 + i * 4].ord) or uint16(wav[45 + i * 4].ord) shl 8))))
      if top < 300: found.add s.name & ": no sound"
      at += s.beats * Beat
  for x in found: echo x
  echo if found.len == 0: "nothing to mend" else: $found.len & " to look at"

proc encode(to: string; scenes: seq[Scene]; first, last: int; wav: string) =
  ## The scenes `first` to `last`, drawn and handed to ffmpeg one after the other, the sound under them.
  let start = frames(scenes[0 ..< first])
  let count = frames(scenes[first .. last])
  var args = @["-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "bgra", "-s", $W & "x" & $H, "-r", $Fps, "-i", "-"]
  if wav.len > 0: args.add ["-ss", $(start / Fps), "-i", wav, "-map", "0:v", "-map", "1:a", "-c:a", "aac", "-b:a", "256k"]
  args.add ["-t", $(count / Fps), "-vf", "scale=out_color_matrix=bt709:out_range=tv,format=yuv420p", "-c:v", "libx264",
            "-preset", "medium", "-crf", "19", "-g", $Fps, "-colorspace", "bt709", "-color_primaries", "bt709",
            "-color_trc", "bt709", "-color_range", "tv", "-movflags", "+faststart", to & ".part.mp4"]
  let p = startProcess("ffmpeg", args = args, options = {poUsePath, poStdErrToStdOut})
  let began = epochTime()
  var at = start
  try:
    for s in scenes[first .. last]:
      for f in 0 ..< s.beats * Beat:
        clock = 1000 + at * 1000 div Fps
        let b = s.draw(f)
        doAssert b.w == W and b.h == H, s.name & ", frame " & $f & ": " & $b.w & " x " & $b.h & ", not the film's size"
        p.inputStream.writeData(addr b.px[0], W * H * 4)
        inc at
      echo s.name, ": ", s.beats * Beat, " frames"
  except IOError: discard                    # (ffmpeg stopped: it says why below)
  p.inputStream.close()
  let said = p.outputStream.readAll()
  if p.waitForExit() != 0: quit("ffmpeg: " & said, 1)
  moveFile(to & ".part.mp4", to)             # (a render stopped half way never looks finished)
  echo to, ": ", count, " frames, ", W, " x ", H, ", made in ", formatFloat(epochTime() - began, ffDecimal, 1), " s"

proc runFilm*(title: string; scenes: seq[Scene]; sound: proc (): string = nil) =
  ## The program of a film: draws it, one scene of it, some of its frames, or its sound.
  const Usage = """
  make FILM.mp4 [SCENE]    the film, or one scene of it, with its sound
  still 120 480 ...        these frames, as still-0120.png...
  sound TRACK.wav          the sound alone
  plan                     the scenes, and the frame each starts at
  contact [SHEET.png]      three frames of each scene, side by side
  check                    words off the page, too small, gone too soon; a scene with no sound
  time                     how long the kit takes to draw it all
  --tall                   1080 x 1920, for phones (else 1920 x 1080)"""
  var args = commandLineParams()
  if "--tall" in args:
    swap(W, H)
    args.delete(args.find("--tall"))
  if args.len == 0: quit(Usage)
  openStudio(title)
  case args[0]
  of "make":
    if args.len < 2: quit(Usage)
    if findExe("ffmpeg").len == 0:
      quit("ffmpeg is not installed: it packs the frames (apt, brew, winget or pkg install ffmpeg)")
    var first = 0
    var last = scenes.high
    if args.len > 2:
      first = -1
      for i, s in scenes:
        if s.name == args[2]: (first, last) = (i, i)
      if first < 0: quit("no scene is named " & args[2] & " (see: plan)")
    var wav = ""
    if sound != nil:
      wav = getTempDir() / ("film-" & $getCurrentProcessId() & ".wav")
      writeFile(wav, sound())
    encode(args[1], scenes, first, last, wav)
    if wav.len > 0: removeFile(wav)
  of "still":
    var start = 0
    for s in scenes:
      var want: seq[int]
      for a in args[1 .. ^1]:
        let n = try: parseInt(a) except ValueError: quit(a & " is not a frame's number")
        if n in start ..< start + s.beats * Beat: want.add n - start
      if want.len > 0:
        # (the scene run up to the frame: its clicks have to happen)
        for f in 0 .. max(want):
          clock = 1000 + (start + f) * 1000 div Fps
          let b = s.draw(f)
          if f in want:
            let name = "still-" & align($(start + f), 4, '0') & ".png"
            if not savePng(b, name): quit("could not write " & name)
            echo name
      start += s.beats * Beat
  of "sound":
    if args.len < 2 or sound == nil: quit(if sound == nil: "this film has no sound" else: Usage)
    writeFile(args[1], sound())
  of "contact": contact(scenes, if args.len > 1: args[1] else: "contact.png")
  of "check": check(scenes, sound)
  of "plan":
    var start = 0
    for s in scenes:
      echo align($start, 5), "  ", s.name, " (", s.beats, " beats)"
      start += s.beats * Beat
    echo align($start, 5), "  the end, ", formatFloat(start / Fps, ffDecimal, 1), " s"
  of "time":
    let began = epochTime()
    var at = 0
    for s in scenes:
      for f in 0 ..< s.beats * Beat:
        clock = 1000 + at * 1000 div Fps
        discard s.draw(f)
        inc at
    echo at, " frames of ", W, " x ", H, " drawn in ", formatFloat(epochTime() - began, ffDecimal, 1), " s"
  else: quit(Usage)
