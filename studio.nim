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

import std/[math, os, osproc, sequtils, streams, strutils, tables, random, times]
from std/unicode import runes, runeLen, runeAtPos, `$`
import retroui
import retroui/[headless, imaging]
import retroui/uirelays/[coords, input, screen]
from retroui/gfx import presentWait, readFramePicture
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

proc send*(kind: EventKind; x, y: int; clicks = 1; wheel = 0) =
  ## The mouse in the window drawn next: moved, pressed, let go (`x`, `y` its pixels), its wheel turned.
  var e = Event(kind: kind, x: x, y: y, button: LeftButton, clicks: clicks)
  if kind == MouseWheelEvent:
    e = Event(kind: kind, y: wheel)          # (in notches: three rows each)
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

# ---- a hand that uses the app ---------------------------------------------------------------------

type Step* = object
  at: int
  name, text: string

proc click*(at: int; name: string): Step = Step(at: at, name: name)
  ## At frame `at` the control called `name` is pressed: a button's label, the label before a box.
proc write*(at: int; text: string): Step = Step(at: at, text: text)
  ## From frame `at` on `text` is typed, a letter each two frames.

var
  handAt, handFrom: tuple[x, y: float]

proc whereIs*(name: string): tuple[x, y: float] =
  ## The middle of the control called `name` in the window drawn last.
  let i = findNode(nodes, name)
  if i < 0: quit("no control is called \"" & name & "\" here. There are: " &
                 nodes.filterIt(it.name.len > 0).mapIt(it.name).deduplicate.join(", "))
  (float(nodes[i].x) + nodes[i].w / 2, float(nodes[i].y) + nodes[i].h / 2)

proc hand*(f: int; w, h: int; steps: openArray[Step]): tuple[x, y: float; down: bool] =
  ## Uses the window drawn next, `w` by `h`, as a person would: call it each frame of the scene,
  ## before the window. Gives where the pointer is in the window, for `pointer` to draw it.
  if f == 0: handAt = (float(w) * 0.7, float(h + 60))
  for s in steps:
    if s.text.len > 0:
      let i = (f - s.at) div 2
      if (f - s.at) mod 2 == 0 and i in 0 ..< s.text.runeLen: typeText($s.text.runeAtPos(i))
      continue
    if f == s.at - 16: handFrom = handAt
    if f in s.at - 16 .. s.at:
      let to = whereIs(s.name)
      let t = inOut(span(float(f), float(s.at - 16), float(s.at - 2)))
      handAt = (lerp(handFrom.x, to.x, t), lerp(handFrom.y, to.y, t))
    if f == s.at: send(MouseDownEvent, int(handAt.x), int(handAt.y))
    if f == s.at + 5: send(MouseUpEvent, int(handAt.x), int(handAt.y))
    result.down = result.down or f in s.at .. s.at + 4
  send(MouseMoveEvent, int(handAt.x), int(handAt.y))
  (result.x, result.y) = (handAt.x, handAt.y)

# ---- type -----------------------------------------------------------------------------------------

proc face*(px: float; bold = true; mono = false): TextStyle = style(bold = bold, mono = mono, size = px / 12)

proc tighter(s: string; px: float; mono: bool): float =
  ## How much closer the letters of large type stand, in pixels: none under 44, all of it from 84.
  if mono or s.anyIt(it > '\x7f'): 0.0       # (Arabic joins, an accent is two bytes: drawn whole)
  else: px * 0.028 * clamp((px - 44) / 40, 0.0, 1.0)

proc widthOf*(s: string; px: float; bold = true; mono = false): int =
  textWidth(s, face(px, bold, mono)) - int(tighter(s, px, mono) * float(max(0, s.len - 1)))

proc say*(x, y: int; s: string; px: float; c: Color; bold = true; mono = false) =
  ## Words `px` high; large ones set tighter, as type that size is.
  let st = face(px, bold, mono)
  let less = tighter(s, px, mono)
  if less == 0:
    text(x, y, s, c, st)
    return
  for i in 0 .. s.high:
    text(x + textWidth(s[0 ..< i], st) - int(less * float(i)), y, $s[i], c, st)

proc rise*(x, y: int; s: string; px: float; c: Color; f, at: float; until = 1e9; bold = true; mono = false) =
  ## A line that comes up from behind an edge at `at`, and goes on up past it at `until`.
  if f < at or f > until + 8: return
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

proc shadowed*(r: Rect; radius: float; strength = 0.35) =
  softRoundRect(rect(r.x, r.y + 26, r.w, r.h), radius + 10, 70, fade(color(0, 0, 0), strength))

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
