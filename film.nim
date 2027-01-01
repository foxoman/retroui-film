## The Retro Nim UI film -- a retroui app whose window is a video, wide and tall.
##
## Every frame is drawn by the kit into memory: the windows in it are real windows with real
## controls, the pointer really clicks and drags them, the soundtrack is worked out here too.
## The studio it is made in is studio.nim; a film to start your own from is starter.nim.
##
##   nim c -d:release -d:useMalloc -d:retroNoSystemFont film.nim
##   ./film make film.mp4                  1920 x 1080
##   ./film make film-tall.mp4 --tall      1080 x 1920, for phones
##   ./film still 120 480                  frames 120 and 480 as PNGs
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net -- sultan@foxoman.net

import std/[math, os, random, strutils]
import retroui, studio
import retroui/[imaging, mobile, charts, dashboard]
from retroui/photo import resample

const
  Source = staticRead("film.nim")
  Lines = Source.count('\n') + staticRead("studio.nim").count('\n')
  TinyKB = 998                    # `retrokit tiny examples/hello.nim --looks:classic`, measured
  Shots = currentSourcePath().parentDir / "shots"

  Teal = color(0, 128, 128)       # the desktop of 1992
  Navy = color(0, 0, 128)
  Silver = color(192, 192, 192)
  Sun = color(255, 225, 77)
  Ember = color(238, 120, 46)
  Ink = color(15, 17, 22)
  White = color(255, 255, 255)

type Part = enum code, looks, schemes, rows, charts21, real, qaws, daftar, jamra, ramsa, playing, everywhere, floppy, reveal, finish

const Beats: array[Part, int] = [24, 24, 8, 4, 4, 4, 12, 12, 12, 12, 12, 16, 12, 12, 12]

proc startOf(s: Part): int =
  for k in Part:
    if k == s: return
    result += Beats[k] * Beat

const Total = block:
  var n = 0
  for b in Beats: n += b * Beat
  n

# ---- 1: the code, and the app it is ---------------------------------------------------------------

const Hello = """
import retroui

var name = "World"
var greeting = ""

app "Hello", 320, 120:
  row([50, -1]):
    label "&Name:"
    edit name
  row:
    if button("&Greet", isDefault = true):
      greeting = "Hello, " & name & "!"
    if button("E&xit"): quitApp()
  label greeting"""

var
  lineEnd: seq[int]                       # the frame each line is typed by
  lineFrom: seq[int]
  codeText = ""
  name = "World"
  greeting = ""

proc planTyping() =
  if lineEnd.len > 0: return
  var at = 6
  for l in Hello.splitLines:
    lineFrom.add at
    if l.len > 0: at += max(4, int(float(l.strip.len) * 0.62)) + 5
    lineEnd.add at

proc typedBy(f: int): string =
  let lines = Hello.splitLines
  for i, l in lines:
    if f < lineFrom[i]: break
    let indent = l.len - l.strip(trailing = false).len
    let body = l.len - indent
    let t = span(float(f), float(lineFrom[i]), float(lineEnd[i] - 5))
    if i > 0: result.add "\n"
    result.add l[0 ..< indent + int(ceil(t * float(body)))]

proc keysAt(f: int): bool = typedBy(f).len > typedBy(f - 1).len

proc codeScene(f: int): Bitmap =
  planTyping()
  codeText = typedBy(f)
  proc done(line: int): bool = f >= lineEnd[line - 1] - 2
  let
    CW = shape(1040, 1030)
    CH = shape(790, 780)
    HW = shape(790, 900)
    HH = 372
    Off = CW + 100                           # (where Hello is in the pass: beside the code)
    HX = shape(1096, 90)                     # (and in the film)
    HY = shape(130, 210)
    CX = shape(28, 25)
    CY = shape(130, 640)
  # the hand: into the box, "Nim" typed over "World", Greet pressed
  let edX = float(HX + 476)
  let edY = float(HY + 116)
  let gx = float(HX + 106)
  let gy = float(HY + 200)
  var mx, my = 0.0
  let t1 = inOut(span(float(f), 204, 226))
  let t2 = inOut(span(float(f), 254, 270))
  mx = lerp(lerp(float(HX + 604), edX, t1), gx, t2)
  my = lerp(lerp(float(H + 50), edY, t1), gy, t2)
  if f in 204 .. 284: send(MouseMoveEvent, int(mx) - HX + Off, int(my) - HY)
  if f == 229: send(MouseDownEvent, int(mx) - HX + Off, int(my) - HY, 1)
  if f == 231: send(MouseUpEvent, int(mx) - HX + Off, int(my) - HY)
  if f == 233: send(MouseDownEvent, int(mx) - HX + Off, int(my) - HY, 2)
  if f == 235: send(MouseUpEvent, int(mx) - HX + Off, int(my) - HY)
  if f == 240: typeText("N")
  if f == 245: typeText("i")
  if f == 250: typeText("m")
  if f == 274: send(MouseDownEvent, int(mx) - HX + Off, int(my) - HY)
  if f == 280: send(MouseUpEvent, int(mx) - HX + Off, int(my) - HY)
  let opened = done(6)
  if not opened and keysAt(f):                 # (the editor's own line goes down with the typing)
    headlessInput(Event(kind: KeyDownEvent, key: KeyEnd, mods: {CtrlPressed}, hasMods: true))
    headlessInput(Event(kind: KeyUpEvent, key: KeyEnd, mods: {}, hasMods: true))
  for k in ["code", "hello"]:
    if k notin filmWindows: filmWindows[k] = (ref MdiWindow)(open: true, noPin: true)
  let cw = filmWindows["code"]
  let hw = filmWindows["hello"]
  cw.title = "hello.nim"
  hw.title = "Hello"
  cw.r = rect(0, 0, CW, CH)
  hw.r = rect(Off, 0, HW, HH)
  let both = pass(Off + HW, CH, lookClassic, Classic, shape(290, 286), proc () =
    pushFrame(rect(0, 0, Off + HW, CH))
    if beginMdi(CH, "typing", Teal):
      mdiWindow(cw[]):
        codeEdit(codeText, lines = -1, lineNumbers = false)
        # (the caret, where the typing is)
        if f < lineEnd[^1] + 8 or (f div 15) mod 2 == 0:
          let r = ui.lastRect
          let mono = TextStyle(mono: true)
          let ls = codeText.splitLines
          fill(rect(r.x + 2 + dp(4) + textWidth(ls[^1], mono), r.y + 4 + (ls.len - 1) * FontH, dp(1) + 1, FontH - 2),
               color(0, 0, 0))
      if opened:
        mdiWindow(hw[]):
          if done(7):
            row([50, -1]):
              if done(8): label "&Name:"
              if done(9): edit name
          if done(10):
            row:
              if done(11):
                if button("&Greet", isDefault = true):
                  greeting = "Hello, " & name & "!"
              if done(13):
                if button("E&xit"): quitApp()
          if done(14): label greeting
      endMdi()
    discard popFrame())
  proc cut(x, w, h: int): Bitmap =
    result = newBitmap(w, h)
    for y in 0 ..< h: copyMem(addr result.px[y * w], addr both.px[y * both.w + x], w * 4)
    result.opaque = true
    changed(result)
  let codePic = cut(0, CW, CH)
  let helloPic = cut(Off, HW, HH)
  sheet(proc () =
    fill(rect(0, 0, W, H), Teal)
    let ff = float(f)
    # (the window comes in from the foot as the film opens)
    let cy = CY + int((1 - outExpo(span(ff, -8, 14))) * 300)
    let off = int(pow(span(ff, 348, 360), 2.4) * 2000)      # (all of it leaves to the left)
    let cx = CX - off
    let hx = HX - off
    fill(rect(cx + 12, cy + 12, CW, CH), fade(color(0, 0, 0), 0.28))
    drawBitmap(rect(cx, cy, CW, CH), codePic)
    let at = float(lineEnd[5] - 2)
    let big = shape(176.0, 218.0)
    rise(shape(1110, 60), shape(330, 160), "One", big, White, ff, 2, at - 9)
    rise(shape(1110, 60), shape(514, 380), "Nim file.", big, White, ff, 6, at - 9)
    if opened:
      let t = span(ff, at, at + 9)
      let k = lerp(0.72, 1.0, outCubic(t))
      if t >= 1:
        fill(rect(hx + 12, HY + 12, HW, HH), fade(color(0, 0, 0), 0.28))
        drawBitmap(rect(hx, HY, HW, HH), helloPic)
      else:
        drawBitmapTurned(helloPic, float(HX) + HW / 2, float(HY) + HH / 2, float(HW) * k, float(HH) * k)
    let px = shape(106.0, 128.0)
    rise(shape(1096, 60), shape(610, 1450), "That's the", px, White, ff, 296, 350)
    rise(shape(1096, 60), shape(726, 1590), "whole program.", px, White, ff, 301, 352)
    if f in 204 .. 348: pointer(mx, my, f in 274 .. 279))

# ---- 2: six looks -----------------------------------------------------------------------------------

type LookCard = tuple[look: UiLook; name, words, code: string; light, dark: Color; onLight, onDark: Color]

const LookCards: array[6, LookCard] = [
  (lookClassic, "Classic", "Windows 3.1, 1992", "lookClassic", Teal, color(0, 64, 66), White, White),
  (lookGloss, "Gloss", "iOS 6, 2012", "lookGloss", color(120, 136, 158), color(28, 34, 44), White, White),
  (lookHarmony, "Harmony", "Flat and quick", "lookHarmony", color(214, 222, 232), color(24, 27, 33), Ink, White),
  (lookWeb, "Web", "From one color, or a DESIGN.md", "lookWeb", color(235, 235, 236), color(32, 32, 35), Ink, White),
  (lookLumen, "Lumen", "Windows 11's way", "lookLumen", color(178, 205, 232), color(16, 42, 72), Ink, White),
  (lookGlass, "Glass", "Today's iOS", "lookGlass", color(255, 196, 120), color(58, 28, 74), Ink, White)]

var
  span3 = 0
  late = true
  rate = 40
  occupied = 0.62
let week = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

proc deskBody(chartH: int; beat: float) =
  ## The app the looks are tried on: a hotel's evening.
  proc rooms() =
    var v: seq[float]
    for i in 0 .. 6:
      let a = 52 + 40 * abs(sin(float(i) * 0.55 + 0.5 + floor(beat / 4) * 0.8))
      let b = 52 + 40 * abs(sin(float(i) * 0.55 + 0.5 + (floor(beat / 4) - 1) * 0.8))
      v.add lerp(b, a, outCubic(clamp((beat mod 4) / 1.2, 0.0, 1.0)))
    chart("Rooms", chBar, week, [series("Rooms", v)], height = chartH,
          opts = ChartOpts(frame: false, legend: laNone, lo: 0, hi: 100, palette: @[accentColor()]))
  proc ring() = ringProgress(occupied, size = dp(118), caption = "occupied", color = accentColor(), countUp = false)
  if tall:
    heading "Tonight"
    segmented(["Day", "Week", "Month"], span3, w = dp(200))
    rooms()
    row([-2, -3]):
      col: ring()
      col:
        toggle("Late checkout", late)
        slider(rate, 0, 100)
  else:
    row([-3, -2]):
      col:
        heading "Tonight"
        segmented(["Day", "Week", "Month"], span3, w = dp(200))
        rooms()
      col:
        ring()
        toggle("Late checkout", late)
        slider(rate, 0, 100)
  row:
    discard button("Check &in", isDefault = true)
    discard button("&Message")
    spring()
    statusPill("On time", stGood)

proc wallpaper(dark: bool; f: float) =
  ## Glass wants something behind it: three great discs that drift.
  let (a, b, c) = if dark: (color(58, 28, 74), color(196, 62, 88), color(240, 140, 66))
                  else: (color(255, 206, 138), color(244, 112, 92), color(74, 144, 210))
  fill(rect(0, 0, W, H), a)
  let (w, h) = (float(W), float(H))
  disc(w * 0.78 + 30 * sin(f / 40), h * 0.185, 560, b)
  disc(w * 0.98, h * 0.89 + 26 * sin(f / 33), 470, c)
  disc(w * shape(0.32, 0.1) + 24 * sin(f / 37), h * shape(1.09, 0.62), 420, mixColor(a, b, 0.45))

proc lookFrame(k: int; dark: bool; f: int): Bitmap =
  let c = LookCards[k]
  let beat = float(f) / Beat
  let th = if dark: lookSchemes(c.look).dark else: lookSchemes(c.look).light
  let PW = shape(1110, 980)
  let PH = shape(700, 1010)
  let pic = filmWindow("desk", "Front Desk", PW, PH, c.look, th, shape(220, 246), proc () =
    deskBody(dp(shape(162, 132) - (if c.look in {lookWeb, lookLumen}: 22 else: 0)), beat))
  let radius = case c.look
               of lookClassic: 0.0
               of lookWeb: 20.0
               of lookLumen: 18.0
               else: 30.0
  discard rounded(pic, radius)
  let ink = if dark: c.onDark else: c.onLight
  let into = float(f - k * 4 * Beat)            # (frames since this look came)
  sheet(proc () =
    if c.look == lookGlass: wallpaper(dark, float(f)) else: fill(rect(0, 0, W, H), if dark: c.dark else: c.light)
    let y = shape(190, 690)
    let x = shape(740, 50) + int((1 - outExpo(span(float(f), -1, 16))) * 1200)
    if c.look == lookClassic: fill(rect(x + 14, y + 14, PW, PH), fade(color(0, 0, 0), 0.3))
    else: shadowed(rect(x, y, PW, PH), radius, if dark: 0.5 else: 0.28)
    drawBitmap(rect(x, y, PW, PH), pic)
    let tx = shape(90, 60)
    let ty = shape(236, 160)
    if k == 0: rise(tx, ty, "Six looks.", shape(62.0, 68.0), ink, float(f), 4)
    else: say(tx, ty, "Six looks.", shape(62.0, 68.0), ink)
    rise(tx - 6, shape(350, 240), c.name, if tall: 200.0 elif c.name.len > 6: 138.0 else: 178.0, ink, into, 2)
    rise(tx + 2, shape(560, 478), c.words, shape(36.0, 44.0), ink, into, 6, bold = false)
    say(tx + 2, shape(690, 562), "setLook(" & c.code & ")", shape(34.0, 42.0), ink, mono = true))

proc wipe(a, b: Bitmap; t: float; edge: Color): Bitmap =
  ## `b` drawn over `a` from the right, `t` of the way.
  let x = int(float(W) * (1 - inOut(t)))
  sheet(proc () =
    drawBitmap(rect(0, 0, W, H), a)
    pushClip(rect(x, 0, W - x, H))
    drawBitmap(rect(0, 0, W, H), b)
    popClip()
    if t > 0 and t < 1: fill(rect(x - 6, 0, 6, H), edge))

proc looksScene(f: int): Bitmap =
  let k = min(5, f div (4 * Beat))
  let g = f - k * 4 * Beat
  let dark = g >= 2 * Beat
  # what moves in the app, on the beat
  span3 = (f div (2 * Beat)) mod 3
  late = (f div Beat) mod 4 < 2
  rate = int(50 + 38 * sin(float(f) / 34))
  occupied = [0.62, 0.71, 0.83, 0.90, 0.78, 0.96][k]
  let here = lookFrame(k, dark, f)
  if g < 9 and k > 0:
    let was = lookFrame(k - 1, true, f)
    return wipe(was, here, span(float(g), 0, 9), White)
  if g in 2 * Beat ..< 2 * Beat + 8:
    let was = lookFrame(k, false, f)
    # (the lights go out: a circle from the app's switch)
    let t = inOut(span(float(g), 2 * Beat, 2 * Beat + 8))
    let r = int(t * 1950)
    let sx = shape(1610, 640)
    let sy = shape(560, 1420)
    return sheet(proc () =
      drawBitmap(rect(0, 0, W, H), was)
      if r > 0:
        beginMask(rect(sx - r, sy - r, 2 * r, 2 * r), float(r))
        drawBitmap(rect(0, 0, W, H), here)
        endMask())
  here

# ---- 3: the color schemes -----------------------------------------------------------------------------

var schemePics: seq[Bitmap]

proc lookOf(n: string): UiLook =
  if n.startsWith("Glass"): lookGlass
  elif n.startsWith("Gloss"): lookGloss
  elif n.startsWith("Harmony"): lookHarmony
  elif n.startsWith("Web"): lookWeb
  elif n.startsWith("Lumen"): lookLumen
  else: lookClassic

proc makeSchemes() =
  if schemePics.len > 0: return
  var on = true
  var v = 60
  var w = "Muscat"
  for i, s in builtinThemes:
    let l = lookOf(s.name)
    schemePics.add rounded(filmWindow("s", s.name, 400, 380, l, s.theme, 200, proc () =
      edit w
      row:
        discard button("OK", isDefault = true)
        discard button("Cancel")
      checkbox("Sound", on)
      progress(0.3 + 0.6 * float(i mod 7) / 7, showText = false)
      slider(v, 0, 100)), if l == lookClassic: 0.0 else: 18.0)

proc schemesScene(f: int): Bitmap =
  makeSchemes()
  let n = schemePics.len
  let Cols = shape(9, 5)
  let Rows = shape(5, 9)
  const CellW = 436.0
  const CellH = 416.0
  # two tiles of the middle row say how many there are: 43 schemes and those two are 45 places
  let gap = shape(3, 1)
  let mid = Rows div 2
  doAssert n == Cols * Rows - 2, $n & " color schemes: the wall has room for " & $(Cols * Rows - 2)
  let ff = float(f)
  let back = inOut(span(ff, 6, 62))
  let zoom = lerp(shape(1.22, 1.0), shape(0.462, 0.47), back) * lerp(1.0, 1.05, span(ff, 56, 120))
  # (the camera starts on the number and ends on the wall's middle)
  let look = lerp(float(gap) + 0.5, float(Cols - 1) / 2, back)
  let nx = W / 2 + (float(gap) + 0.5 - look) * CellW * zoom
  let shown = int(lerp(1, float(n), outCubic(span(ff, 0, 46))))
  sheet(proc () =
    fill(rect(0, 0, W, H), Ink)
    var i = 0
    for r in 0 ..< Rows:
      for c in 0 ..< Cols:
        if r == mid and c in gap .. gap + 1: continue
        let x = W / 2 + (float(c) - look) * CellW * zoom
        let y = H / 2 + float(r - mid) * CellH * zoom
        let d = hypot(float(c - gap) - 0.5, float(r - mid) * 1.2)
        let t = span(ff, d * 5 - 5, d * 5 + 6)
        let k = zoom * (0.6 + 0.4 * outExpo(t))
        if t > 0 and x > -500 and x < float(W + 500) and y > -500 and y < float(H + 500):
          let p = schemePics[i]
          drawBitmapTurned(p, x, y, float(p.w) * k, float(p.h) * k, alpha = int(255 * min(1.0, t * 2)))
        inc i
    let px = 330 * zoom
    let num = $shown
    say(int(nx) - widthOf(num, px) div 2, int(H / 2 - px * 0.80), num, px, Sun)
    let w = "color schemes"
    let p2 = 88 * zoom
    say(int(nx) - widthOf(w, p2) div 2, int(H / 2 + px * 0.24), w, p2, White))

# ---- 4: controls for real work -------------------------------------------------------------------------

const
  First = ["Layla", "Omar", "Sofia", "James", "Noor", "Mei", "Yusuf", "Anna", "Tariq", "Elena", "Ravi", "Hana"]
  Last = ["Haddad", "Said", "Rossi", "Miller", "Aziz", "Chen", "Demir", "Novak", "Hamdan", "Costa", "Nair", "Sato"]
  Kinds = ["Sea view", "Garden", "Suite", "Twin", "Family"]

var
  rowCols = @[Column(title: "Booking", width: 74, align: alRight), Column(title: "Guest", width: 118),
              Column(title: "Room", width: 74), Column(title: "Nights", width: 54, align: alRight),
              Column(title: "Rate", width: 66, align: alRight), Column(title: "Status", width: 34, kind: ckColor),
              Column(title: "Paid", width: 84, kind: ckProgress)]
  rowSel = 0
  rowTop = 0

proc rowsScene(f: int): Bitmap =
  let ff = float(f)
  let PW = shape(1240, 1200)
  let PH = shape(1000, 1200)
  # (the wheel, turned hard: the grid is asked for the rows in view and no more)
  let want = int(pow(span(ff, 6, 52), 3.2) * 33_400)
  if want > rowTop:
    send(MouseMoveEvent, 500, 600)
    send(MouseWheelEvent, 0, 0, wheel = rowTop - want)
    rowTop = want
  let pic = filmWindow("rows", "Bookings", PW, PH, lookClassic, Classic, 210, proc () =
    grid(rowCols, 100_000, proc (row, col: int): string =
      let h = (row * 7919 + 104729) mod 99991
      case col
      of 0: insertSep($(row + 1), ',')
      of 1: First[h mod 12] & " " & Last[(h div 12) mod 12]
      of 2: Kinds[(h div 7) mod 5]
      of 3: $(1 + h mod 9)
      of 4: $(38 + h mod 90) & ".000"
      of 5: ["green", "orange", "green", "navy", "red", "green"][h mod 6]
      else: $(float(h mod 11) / 10), rowSel, height = -1))
  sheet(proc () =
    fill(rect(0, 0, W, H), Navy)
    let x = shape(800, 60) + int((1 - outExpo(span(ff, -2, 14))) * 500)
    drawBitmap(rect(x, shape(130, 790), PW, PH), pic)
    let px = shape(172.0, 222.0)
    rise(shape(90, 60), shape(330, 130), "100,000", px, Sun, ff, 1)
    rise(shape(90, 60), shape(516, 350), "rows.", px, White, ff, 4)
    rise(shape(96, 66), shape(730, 620), "Only the ones in view", shape(38.0, 46.0), White, ff, 9, bold = false)
    rise(shape(96, 66), shape(778, 678), "are ever made.", shape(38.0, 46.0), White, ff, 11, bold = false))

proc chartsScene(f: int): Bitmap =
  let ff = float(f)
  proc g(i: int): float = outCubic(span(ff, float(i) * 3, float(i) * 3 + 26))
  let pal = @[color(0, 128, 128), Ember, color(0, 0, 128), color(250, 196, 40), color(196, 48, 60),
              color(110, 150, 170)]
  proc o(lo, hi: float): ChartOpts = ChartOpts(frame: false, legend: laNone, lo: lo, hi: hi, palette: pal, smooth: true,
                                             format: NumFormat(decimals: 0))
  send(MouseMoveEvent, OutsideWindow, OutsideWindow)
  let PH = shape(760, 1300)
  let ch = shape(340, 400)
  let pic = pass(W, PH, lookHarmony, HarmonyLight, shape(170, 150), proc () =
    fill(rect(0, 0, W, PH), White)
    let labels = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug"]
    proc at(i: int; draw: proc ()) =
      let across = shape(3, 2)
      pushFrame(rect(30 + (i mod across) * shape(625, 520), 30 + (i div across) * (ch + 30), shape(600, 500), ch))
      withId(i): draw()
      discard popFrame()
    at(0, proc () =
      var a, b: seq[float]
      for i in 0 .. 7:
        a.add (30 + 50 * abs(sin(float(i) * 0.6))) * g(0)
        b.add (24 + 44 * abs(cos(float(i) * 0.5))) * g(0)
      chart("Rooms sold", chBar, labels, [series("2025", a), series("2026", b)], height = ch, opts = o(0, 100)))
    at(1, proc () =
      var a, b: seq[float]
      for i in 0 .. 7:
        a.add (20 + 9 * float(i) + 8 * sin(float(i) * 1.7)) * g(1)
        b.add (12 + 5 * float(i) + 9 * cos(float(i) * 1.1)) * g(1)
      chart("Revenue", chArea, labels, [series("A", a), series("B", b)], height = ch, opts = o(0, 100)))
    at(2, proc () =
      chart("Where guests come from", chDonut, ["Direct", "Web", "Agents", "Groups"], [series("Share", [round(42 * g(2) + 1), 28, 18, round(11 + 43 * (1 - g(2)))])],
            height = ch, opts = o(NaN, NaN)))
    at(3, proc () =
      var q = o(0, 100)
      q.bands = @[(upTo: 50.0, color: color(196, 48, 60)), (upTo: 80.0, color: color(250, 196, 40)),
                  (upTo: 100.0, color: color(0, 128, 128))]
      chart("Guest score", chGauge, [], [series("Score", [86 * g(3)])], height = ch, opts = q))
    at(4, proc () =
      var vs: seq[Series]
      for s in 0 .. 4:
        var v: seq[float]
        for i in 0 .. 7: v.add (50 + 50 * sin(float(s) * 1.1 + float(i) * 0.7)) * g(4)
        vs.add series(week[s], v)
      chart("Arrivals", chHeatmap, labels, vs, height = ch, opts = o(0, 100)))
    at(5, proc () =
      chart("Service", chRadar, ["Rooms", "Food", "Pool", "Spa", "Staff", "Value"],
            [series("This year", [95 * g(5), 90 * g(5), 92 * g(5), 84 * g(5), 96 * g(5), 88 * g(5)]),
             series("Last year", [50 * g(5), 40 * g(5), 60 * g(5), 55 * g(5), 45 * g(5), 52 * g(5)])], height = ch,
            opts = o(0, 100))))
  sheet(proc () =
    fill(rect(0, 0, W, H), White)
    drawBitmap(rect(0, shape(20, 560), W, PH), pic)
    if tall:
      rise(60, 140, "21 kinds", 190, Ink, ff, 2)
      rise(60, 335, "of chart.", 190, Ink, ff, 5)
    else: rise(90, 820, "21 kinds of chart.", 150, Ink, ff, 2))

# ---- 5: real apps ---------------------------------------------------------------------------------------

type
  Shot = object
    until: int                      # the scene's frame it is cut at
    pic: proc (f: int): Bitmap      # what is filmed, by the scene's frame
    a, b: View                      # where the camera is as the shot starts, and as it ends
    at, focus: (float, float)
    depth, fog, radius, bezel: float
  Product = object
    icon, name, arabic, line, more: string
    ground, ink, accent: Color

const
  Takes = currentSourcePath().parentDir / "takes"
  Qaws = Product(icon: "qaws", name: "Qaws", arabic: "قوس", line: "A calm browser.", more: "Tabs, spaces, split view. Android.",
                 ground: color(250, 236, 222), ink: color(62, 34, 20), accent: color(160, 68, 20))
  Daftar = Product(icon: "daftar", name: "Daftar", arabic: "دفتر", line: "A paper notebook.", more: "15 pens, in 7.5 MB. Android.",
                   ground: color(232, 225, 213), ink: color(44, 34, 58), accent: color(178, 70, 46))
  Jamra = Product(icon: "jamra", name: "Jamra", arabic: "جمرة", line: "A Hacker News reader.", more: "Desktops, Android and the web.",
                  ground: color(243, 241, 237), ink: color(38, 28, 24), accent: color(196, 82, 28))
  Ramsa = Product(icon: "ramsa", name: "Ramsa TV", arabic: "رمسة", line: "Your own channels.", more: "Live TV, films and series. Android.",
                  ground: color(14, 9, 11), ink: color(255, 255, 255), accent: color(240, 46, 76))
  Playing = Product(icon: "playing", name: "Now Playing", arabic: "", line: "Any app's music.", more: "It floats over the others. Android.",
                    ground: color(0, 0, 0), ink: color(255, 255, 255), accent: color(255, 134, 122))

proc still(name: string): Bitmap = picture(Shots / "apps" / name & (if name.startsWith("icon"): ".png" else: ".webp"))
proc take(name: string; f: int): Bitmap = footage(Takes / name & ".mp4", f)

proc nameIt(p: Product; f: float) =
  ## The app's name and what it is, where the camera leaves room: at the left, at the top of the tall film.
  let c = p.ground
  let (x, y) = shape((90, 300), (60, 150))
  let side = shape(128, 150)
  let big = shape((if p.name.len > 8: 104.0 else: 150.0), (if p.name.len > 8: 150.0 else: 190.0))
  # (the ground comes up under the words, a strip at a time)
  let full = shape(float(x + max(widthOf(p.name, big), widthOf(p.line, 62))) - 130, 730.0)
  for i in 0 ..< max(W, H) div 10:
    let a = 1 - inOut(clamp((float(i) * 10 - full) / shape(460.0, 230.0), 0.0, 1.0))
    if a < 0.01: break
    let k = fade(c, a)
    if tall: fill(rect(0, i * 10, W, 10), k) else: fill(rect(i * 10, 0, 10, H), k)
  let u = springy(f / Fps * 1.9, 0.25)
  let b = still("icon-" & p.icon)
  drawBitmapTurned(b, float(x + side div 2), float(y + side div 2), float(side) * u, float(side) * u)
  rise(x, y + side + 22, p.name, big, p.ink, f, 3)
  if p.arabic.len > 0: rise(x + side + 30, y + shape(6, 6), p.arabic, shape(88.0, 106.0), p.accent, f, 7)
  let under = y + side + 22 + int(big * 1.3)
  rise(x + 4, under, p.line, shape(62.0, 78.0), p.ink, f, 9)
  rise(x + 4, under + shape(84, 104), p.more, shape(36.0, 46.0), mixColor(p.ground, p.ink, 0.68), f, 13, bold = false)

proc shots(p: Product; list: seq[Shot]; f: int): Bitmap =
  var k = 0
  while k < list.high and f >= list[k].until: inc k
  let s = list[k]
  let began = if k == 0: 0 else: list[k - 1].until
  let t = float(f - began) / float(s.until - began)
  let page = shoot(s.pic(f), lerp(s.a, s.b, t), p.ground, at = s.at, focus = s.focus, depth = s.depth, fog = s.fog, radius = s.radius,
                   bezel = s.bezel, shadow = (if p.ground.r < 40: 0.0 else: 0.3))
  sheet(proc () =
    drawBitmap(rect(0, 0, W, H), page)
    veil(p.ground, 1 - outCubic(span(float(f - began), -1, 11)))      # (a cut lands on the ground and comes up out of it)
    nameIt(p, float(f)))

proc across(a, b: Bitmap; t: float): Bitmap =
  ## `b` over `a`, from its right edge: the same page in Arabic, the whole window the other way round.
  if t <= 0: return a
  if t >= 1: return b
  result = newBitmap(a.w, a.h)
  let x = a.w - int(float(a.w) * t)
  for y in 0 ..< a.h:
    if x > 0: copyMem(addr result.px[y * a.w], addr a.px[y * a.w], x * 4)
    if x < a.w: copyMem(addr result.px[y * a.w + x], addr b.px[y * a.w + x], (a.w - x) * 4)
  result.opaque = true

proc near(x, y, wide, high: float; turn = -20.0; tilt = 44.0): View =
  ## A close view: how close, in the wide film and in the tall one.
  view(x, y, shape(wide, high), tilt, turn)

proc rest(wide, high: float): View = view(0.5, 0.5, shape(wide, high))
  ## The whole of it, flat: how each app is left.

const
  Beside = (0.68, 0.52)               # where the camera's point is, clear of the words
  Under = (0.5, 0.66)

proc realScene(f: int): Bitmap =
  let ff = float(f)
  sheet(proc () =
    fill(rect(0, 0, W, H), Ink)
    for i, n in ["qaws", "daftar", "jamra", "ramsa", "playing"]:
      let u = springy((ff - 10 - float(i) * 4) / Fps * 1.9, 0.3)
      if u > 0:
        let (x, y, d) = shape((1180.0 + float(i mod 3) * 250, 400.0 + float(i div 3) * 260, 200.0),
                              (215.0 + float(i mod 3) * 320, 1130.0 + float(i div 3) * 330, 250.0))
        drawBitmapTurned(still("icon-" & n), x, y, d * u, d * u)
    rise(shape(90, 60), shape(300, 420), "Real apps.", shape(168.0, 200.0), White, ff, 1)
    rise(shape(90, 60), shape(490, 660), "Made with it.", shape(118.0, 140.0), Sun, ff, 8))

proc qawsScene(f: int): Bitmap =
  let at = shape(Beside, Under)
  shots(Qaws, @[
    Shot(until: 66, pic: proc (f: int): Bitmap = still("qaws-page"), at: at, focus: (0.14, 0.53), depth: 30, fog: 0.5, radius: 34,
         a: near(0.20, 0.44, 1.75, 2.7), b: near(0.23, 0.50, 1.95, 3.0)),
    Shot(until: 120, pic: proc (f: int): Bitmap = still("qaws-split"), at: at, focus: (0.62, 0.34), depth: 30, fog: 0.5, radius: 34,
         a: near(0.56, 0.36, 1.5, 2.3, 18), b: near(0.66, 0.40, 1.65, 2.5, 18)),
    Shot(until: 180, pic: (proc (f: int): Bitmap =
           across(still(shape("qaws-page", "qaws-phone")), still(shape("qaws-arabic", "qaws-phone-arabic")), inOut(span(float(f), 138, 154)))),
         at: shape((0.715, 0.5), (0.5, 0.67)), radius: shape(34.0, 70.0), bezel: shape(34.0, 26.0), a: rest(0.60, 0.56), b: rest(0.58, 0.545))], f)

proc daftarScene(f: int): Bitmap =
  shots(Daftar, @[
    Shot(until: 74, pic: proc (f: int): Bitmap = take("notebook", f), at: shape((0.70, 0.52), (0.5, 0.74)),
         a: view(0.5, 0.5, shape(1.35, 2.0)), b: view(shape(0.66, 0.75), shape(0.5, 0.46), shape(1.2, 2.06))),
    Shot(until: 122, pic: proc (f: int): Bitmap = take("notebook", f), at: shape(Beside, Under), focus: (0.66, 0.33), depth: 26, fog: 0.4,
         a: near(0.70, 0.34, 1.7, 2.3, -14), b: near(0.72, 0.37, 1.85, 2.5, -14)),
    Shot(until: 180, pic: proc (f: int): Bitmap = still("daftar-pens"), at: shape((0.715, 0.5), (0.5, 0.66)), radius: 24, bezel: 24,
         a: rest(0.63, 0.9), b: rest(0.61, 0.87))], f)

proc jamraScene(f: int): Bitmap =
  let at = shape(Beside, Under)
  shots(Jamra, @[
    Shot(until: 62, pic: proc (f: int): Bitmap = take("jamra", f), at: at, focus: (0.24, 0.20), depth: 28, fog: 0.5, radius: 34,
         a: near(0.30, 0.22, 1.7, 2.7), b: near(0.34, 0.26, 1.85, 2.95)),
    Shot(until: 122, pic: proc (f: int): Bitmap = take("jamra", f), at: at, focus: (0.60, 0.44), depth: 28, fog: 0.5, radius: 34,
         a: near(0.62, 0.42, 1.6, 2.5, 16), b: near(0.66, 0.46, 1.75, 2.7, 16)),
    Shot(until: 180, pic: proc (f: int): Bitmap = take("jamra", f), at: shape((0.715, 0.5), (0.5, 0.64)), radius: 34, bezel: 34,
         a: rest(0.60, 0.9), b: rest(0.58, 0.87))], f)

proc ramsaScene(f: int): Bitmap =
  let at = shape(Beside, Under)
  shots(Ramsa, @[
    Shot(until: 74, pic: proc (f: int): Bitmap = still("ramsa-films"), at: at, focus: (0.50, 0.36), depth: 32, fog: 0.6, radius: 34,
         a: near(0.44, 0.40, 1.65, 2.6), b: near(0.60, 0.46, 1.65, 2.6)),
    Shot(until: 120, pic: proc (f: int): Bitmap = still("ramsa-home"), at: at, focus: (0.44, 0.42), depth: 32, fog: 0.6, radius: 34,
         a: near(0.46, 0.36, 1.7, 2.7, 16), b: near(0.50, 0.42, 1.85, 2.9, 16)),
    Shot(until: 180, pic: proc (f: int): Bitmap = still(shape("ramsa-home", "ramsa-phone")), at: shape((0.715, 0.5), (0.5, 0.67)),
         radius: shape(34.0, 70.0), bezel: shape(34.0, 26.0), a: rest(0.60, 0.56), b: rest(0.58, 0.545))], f)

proc playingScene(f: int): Bitmap =
  shots(Playing, @[
    Shot(until: 104, pic: proc (f: int): Bitmap = take("playing-record", f + 10), at: shape((0.70, 0.5), (0.5, 0.66)), focus: (0.3, 0.5),
         depth: 16, a: view(0.24, 0.5, shape(1.25, 1.9), 40, -18), b: view(0.54, 0.5, shape(0.86, 1.3), 40, -18)),
    Shot(until: 180, pic: proc (f: int): Bitmap = take("playing-card", f - 74), at: shape((0.72, 0.5), (0.5, 0.72)),
         a: view(0.5, 0.5, shape(0.90, 0.76)), b: view(0.5, 0.5, shape(0.94, 0.79)))], f)

# ---- 6: one file, every system ---------------------------------------------------------------------------

const Arabic = @[("Arrivals", "الوصول"), ("Today", "اليوم"), ("Week", "الأسبوع"), ("Month", "الشهر"),
  ("Rooms", "الغرف"), ("Rates", "الأسعار"), ("Settings", "الإعدادات"), ("Checked in", "وصل"), ("Expected", "متوقع"),
  ("Layla", "ليلى"), ("Omar", "عمر"), ("Sofia", "صوفيا"), ("James", "جيمس"), ("Noor", "نور"), ("Mei", "مي"),
  ("Suite 501", "جناح 501"), ("Room 214", "غرفة 214"), ("Room 118", "غرفة 118"), ("Room 320", "غرفة 320"),
  ("Room 207", "غرفة 207"), ("Room 409", "غرفة 409"), ("Occupied", "المشغولة"), ("Free", "الشاغرة"),
  ("Front Desk", "الاستقبال")]

var
  place1 = 0
  seg = 0

proc guests(n: int) =
  tableGroup "":
    for i, (who, room, here) in [("Layla", "Suite 501", true), ("Omar", "Room 214", true), ("Sofia", "Room 118", false),
                                 ("James", "Room 320", false), ("Noor", "Room 207", true), ("Mei", "Room 409", false)]:
      if i >= n: break
      discard tableRow(who, detail = (if here: "Checked in" else: "Expected"), subtitle = room, glyph = nfUser,
                       tint = [Teal, Ember, Navy, color(196, 48, 60), color(46, 139, 87), color(110, 74, 156)][i])

proc arrivals(rows = 5; phone = false) =
  ## One app: a column on a phone, a list beside the page where there is room.
  if phone and isCompact():
    bottomNav([(nfCalendar, "Arrivals"), (nfKey, "Rooms"), (nfCog, "Settings")], place1)
    discard navBar("Arrivals")
    segmented(["Today", "Week", "Month"], seg, w = -1)
    guests(6)
  else:
    row([170, -1]):
      col:
        tableGroup "":
          for i, (g, s) in [(nfCalendar, "Arrivals"), (nfKey, "Rooms"), (nfMoney, "Rates"), (nfCog, "Settings")]:
            discard tableRow(s, glyph = g, selected = i == 0, tint = Teal)
      col:
        row([-1, -1]):
          statTile("Occupied", "86%", 0.86, accentColor())
          statTile("Free", "24", 0.14, goodColor())
        guests(rows)

type Stop = tuple[name: string; w, h, scale: int; look: UiLook; dark, phone: bool]
const StopsWide: array[7, Stop] = [
  ("Windows", 1120, 760, 186, lookLumen, false, false), ("macOS", 1120, 760, 186, lookGlass, false, false),
  ("Linux", 1120, 760, 186, lookClassic, false, false), ("Android", 1080, 780, 156, lookGlass, true, true),
  ("iOS", 470, 960, 122, lookGlass, false, true), ("The web", 1120, 760, 186, lookWeb, false, false),
  ("", 470, 960, 122, lookGlass, false, true)]
const StopsTall: array[7, Stop] = [
  ("Windows", 980, 770, 190, lookLumen, false, false), ("macOS", 980, 770, 190, lookGlass, false, false),
  ("Linux", 980, 770, 190, lookClassic, false, false), ("Android", 940, 840, 150, lookGlass, true, true),
  ("iOS", 540, 1110, 140, lookGlass, false, true), ("The web", 980, 770, 190, lookWeb, false, false),
  ("", 540, 1110, 140, lookGlass, false, true)]

proc everywhereScene(f: int): Bitmap =
  let ff = float(f)
  let k = min(6, f div (2 * Beat))
  let stops = shape(StopsWide, StopsTall)
  let s = stops[k]
  let was = stops[if k == 6: 6 else: max(0, k - 1)]
  let t = outExpo(span(ff, float(k * 2 * Beat), float(k * 2 * Beat + 12)))
  let w = int(lerp(float(was.w), float(s.w), t))
  let h = int(lerp(float(was.h), float(s.h), t))
  let th = if s.dark: lookSchemes(s.look).dark else: lookSchemes(s.look).light
  if k == 6 and uiLanguage() != "ar": setUiLanguage("ar", Arabic)
  proc screenPic(): Bitmap =
    if s.phone:
      pass(w, h, s.look, th, s.scale, proc () = arrivals(6, phone = true), touch = true, em = 16.0)
    else:
      filmWindow("front" & $ord(s.look), "Front Desk", w, h, s.look, th, s.scale, proc () = arrivals())
  let pic = rounded(screenPic(), if s.phone: 46.0 elif s.look == lookClassic: 0.0 else: 22.0)
  if k == 6: setUiLanguage("en")
  sheet(proc () =
    fill(rect(0, 0, W, H), Sun)
    let cx = shape(1300, 540) + (if k == 6: int((1 - outExpo(span(ff, 12 * Beat, 12 * Beat + 14))) * 900) else: 0)
    let r = rect(cx - w div 2, shape(540, 1270) - h div 2, w, h)
    if s.phone:
      shadowed(r, 60, 0.3)
      roundRect(inset(r, -14), 60, Ink)
    elif s.look == lookClassic: fill(rect(r.x + 14, r.y + 14, r.w, r.h), fade(color(0, 0, 0), 0.25))
    else: shadowed(r, 22, 0.3)
    drawBitmap(r, pic)
    if k < 6:
      rise(shape(90, 60), shape(96, 130), "One file.", shape(128.0, 210.0), Ink, ff, 2, 12 * Beat - 8)
      for i in 0 .. 5:
        let on = if i == k: 1.0 elif i < k: 0.42 else: 0.16
        let (x, y) = shape((94, 300 + i * 98), (66 + (i mod 2) * 500, 400 + (i div 2) * 92))
        rise(x, y, stops[i].name, shape(78.0, 76.0), mixColor(Sun, Ink, on), ff, 4 + float(i) * 2, 12 * Beat - 8)
    else:
      rise(shape(90, 60), shape(330, 130), "Right to left,", shape(104.0, 150.0), Ink, ff, 12 * Beat + 2)
      rise(shape(90, 60), shape(452, 290), "too.", shape(104.0, 150.0), Ink, ff, 12 * Beat + 5)
      let ar = "من اليمين إلى اليسار"
      rise(shape(94, 66), shape(620, 500), ar, shape(84.0, 100.0), Ink, ff, 12 * Beat + 12))

# ---- 7: the size ----------------------------------------------------------------------------------------

proc floppyDisk(cx, cy, k: float; shut: float) =
  ## Three and a half inches.
  let x = cx - 320 * k
  let y = cy - 330 * k
  proc r(a, b, w, h: float): Rect = rect(int(x + a * k), int(y + b * k), int(w * k), int(h * k))
  softRoundRect(r(10, 34, 640, 660), 30, 60, fade(color(0, 0, 0), 0.4))
  roundRect(r(0, 0, 640, 660), 22 * k, color(34, 38, 52))
  roundRect(r(4, 4, 632, 652), 20 * k, color(46, 51, 69))
  fill(r(596, 0, 44, 40), Silver)                                # (the corner cut: which way up)
  polygon([(x + 596 * k, y - 1), (x + 641 * k, y - 1), (x + 641 * k, y + 42 * k)], Silver)
  polygon([(x + 596 * k, y), (x + 640 * k, y + 40 * k), (x + 596 * k, y + 40 * k)], color(46, 51, 69))
  # the shutter
  roundRect(r(140, 0, 356, 214), 6 * k, color(34, 38, 52))
  let sx = 150 + shut * 52
  gradientFill(r(sx, 0, 290, 206), color(226, 229, 234), color(168, 173, 182), 6 * k)
  roundRect(r(sx + 178, 30, 74, 146), 4 * k, color(34, 38, 52))
  hline(int(x + sx * k), int(y + 206 * k), int(290 * k), color(110, 115, 124))
  # the label
  roundRect(r(66, 262, 508, 398), 8 * k, color(250, 249, 244))
  fill(r(66, 262, 508, 62), Teal)
  for i in 0 .. 2: fill(r(96, 420 + float(i) * 66, 448, 2), color(190, 200, 210))
  text(int(x + 96 * k), int(y + 366 * k), "HELLO.NIM", color(24, 32, 110), face(50 * k, true, true))
  text(int(x + 96 * k), int(y + 436 * k), "a window, a text box,", color(24, 32, 110), face(33 * k, false, true))
  text(int(x + 96 * k), int(y + 502 * k), "two buttons, a kit", color(24, 32, 110), face(33 * k, false, true))
  text(int(x + 90 * k), int(y + 272 * k), "HD", White, face(38 * k))
  roundRect(r(20, 596, 32, 38), 3 * k, Silver)
  roundRect(r(588, 596, 32, 38), 3 * k, color(24, 27, 38))

proc floppyScene(f: int): Bitmap =
  let ff = float(f)
  const Gone = ["GTK", "Qt", "SDL", "Electron", "Java"]
  sheet(proc () =
    if f < 4 * Beat:
      fill(rect(0, 0, W, H), Ink)
      let gx = shape(90, 60)
      rise(gx, shape(84, 150), "What it needs:", shape(62.0, 68.0), mixColor(Ink, White, 0.6), ff, -10)
      for i, g in Gone:
        let y = shape(196, 270) + i * shape(158, 178)
        let hit = float(6 + i * 6)
        let struck = outExpo(span(ff, hit, hit + 7))
        let px = shape(148.0, 170.0)
        say(gx, y, g, px, if ff >= hit: mixColor(Ink, White, 0.34) else: White)
        if struck > 0: fill(rect(gx - 20, y + int(px * 0.62), int(struck * float(widthOf(g, px) + 44)), 14), Sun)
      rise(shape(1000, 60), shape(420, 1230), "Nothing", shape(178.0, 220.0), Sun, ff, 33)
      rise(shape(1000, 60), shape(602, 1450), "to install.", shape(178.0, 206.0), Sun, ff, 36)
    else:
      fill(rect(0, 0, W, H), Silver)
      let g = ff - 4 * Beat
      let t = g / Fps
      let drop = (1 - springy(t * 1.5, 0.3)) * -900
      floppyDisk(shape(1420.0, 540.0), shape(560.0, 580.0) + drop, shape(1.18, 1.2), clamp(0.5 - 0.5 * cos(span(g, 40, 62) * 2 * PI), 0.0, 1.0))
      rise(shape(90, 60), shape(220, 1020), "Fits on", shape(168.0, 196.0), Ink, g, 3)
      rise(shape(90, 60), shape(398, 1220), "a floppy.", shape(168.0, 196.0), Ink, g, 6)
      # how full it is
      let full = 1474560.0 / 1024
      let used = float(TinyKB) / full
      let on = outCubic(span(g, 24, 58))
      if g > 18:
        let bw = shape(800, 948)
        let bx = shape(96, 66)
        let bar = rect(bx, shape(668, 1530), bw, 54)
        fill(bar, White)
        fill(rect(bar.x, bar.y, int(float(bw) * used * on), bar.h), Navy)
        box(bar, color(0, 0, 0), 2)
        let small = shape(39.0, 44.0)
        say(bx, bar.y - 62, "Hello, with its kit", small, Ink, bold = false)
        say(bx, bar.y + 74, insertSep($int(float(TinyKB) * on), ',') & " KB of 1,440 KB", small, Ink)
        rise(bx, shape(860, 1690), "retrokit tiny hello.nim", small, Ink, g, 40, mono = true))

# ---- 8: what you have been watching -----------------------------------------------------------------------

var sourceText = Source
var sourceTop = 0

proc kept(i: int): string = getTempDir() / ("retroui-film-" & $W & "-" & $i & ".raw")

proc keep(b: Bitmap; i: int) =
  ## The film's frame `i * 8`, half as large, for the player at its end.
  let px = resample(b.px, W, H, W div 2, H div 2)
  var s = newString(px.len * 4)
  copyMem(addr s[0], unsafeAddr px[0], s.len)
  writeFile(kept(i), s)

proc thumb(i: int): Bitmap =
  ## (black before the film was made once: `still` of the last scenes alone)
  result = newBitmap(W div 2, H div 2)
  let s = try: readFile(kept(i)) except IOError: ""
  if s.len == result.px.len * 4: copyMem(addr result.px[0], unsafeAddr s[0], s.len)
  result.opaque = true
  changed(result)

proc revealScene(f: int): Bitmap =
  let ff = float(f)
  let reel = startOf(reveal)
  # the frame that was on the screen draws back into the window it was made in; then the film again
  let shown = if f < 34: reel - 8 else: ((f - 34) * 9) mod (reel - 8)
  let pic0 = thumb(shown div 8)
  let t = inOut(span(ff, 6, 34))
  let
    EX = shape(1110, 670)
    EY = shape(60, 110)
    EW = shape(750, 640)
    EH = shape(960, 1130)
    PX = shape(60, 36)
    PY = shape(60, 110)
    PW = W div 2 + 50
    PH = H div 2 + shape(160, 170)
  let atLine = [("proc codeScene", 0), ("proc looksScene", 1), ("proc schemesScene", 2), ("proc rowsScene", 3),
                ("proc chartsScene", 4), ("proc realScene", 5), ("proc qawsScene", 6), ("proc daftarScene", 7),
                ("proc jamraScene", 8), ("proc ramsaScene", 9), ("proc playingScene", 10), ("proc everywhereScene", 11),
                ("proc floppyScene", 12)]
  var sc = 0
  for s in code .. floppy:
    if shown >= startOf(s): sc = ord(s)
  let line = Source[0 ..< Source.find(atLine[sc][0])].count('\n') + (shown - startOf(Part(sc))) div 24
  if f >= 34 and line div 3 != sourceTop:
    send(MouseMoveEvent, 300, 500)
    send(MouseWheelEvent, 0, 0, wheel = sourceTop - line div 3)
    sourceTop = line div 3
  let ed = filmWindow("src", "film.nim", EW, EH, lookClassic, Classic, 150, proc () =
    codeEdit(sourceText, lines = -1, readOnly = true))
  var pos = shown
  var seen = rect(0, 0, 0, 0)          # (where the picture is in the player)
  let player = filmWindow("play", shape("Retro Nim UI - the film", "The film"), PW, PH, lookClassic, Classic, 200, proc () =
    let r = canvas(0, H div 2)
    fill(r, color(0, 0, 0))
    seen = rect(r.x + (r.w - W div 2) div 2, r.y, W div 2, H div 2)
    drawBitmap(seen, pic0)
    row([-1, 110]):
      slider(pos, 0, Total)
      label "Frame " & insertSep($shown, ','))
  sheet(proc () =
    fill(rect(0, 0, W, H), Teal)
    let u = outExpo(span(ff, 26, 44))
    let ex = int(lerp(float(W + 40), float(EX), u))
    fill(rect(ex + 12, EY + 12, EW, EH), fade(color(0, 0, 0), 0.28))
    drawBitmap(rect(ex, EY, EW, EH), ed)
    if t >= 1:
      fill(rect(PX + 12, PY + 12, PW, PH), fade(color(0, 0, 0), 0.28))
      drawBitmap(rect(PX, PY, PW, PH), player)
    else:
      # (the picture's place in the player, from the whole screen)
      let k = lerp(W / seen.w, 1.0, t)
      let mx = float(seen.x) + seen.w / 2
      let my = float(seen.y) + seen.h / 2
      let cx = lerp(W / 2, float(PX) + mx, t)
      let cy = lerp(H / 2, float(PY) + my, t)
      drawBitmapTurned(player, cx + (PW / 2 - mx) * k, cy + (PH / 2 - my) * k, float(PW) * k, float(PH) * k)
    let lines = insertSep($Lines, ',') & " lines of Nim, music included. No video editor."
    let made = insertSep($Total, ',') & " frames, drawn on two CPU cores"
    if tall:
      rise(60, 1280, "This film is", 150, White, ff, 48)
      rise(60, 1435, "a retroui app.", 150, White, ff, 51)
      rise(64, 1645, lines, 41, White, ff, 56, bold = false)
      rise(64, 1700, made, 41, White, ff, 60, bold = false)
      rise(64, 1755, "No graphics card.", 41, White, ff, 63, bold = false)
    else:
      rise(60, 800, "This film is a retroui app.", 74, White, ff, 48)
      rise(64, 906, lines, 35, White, ff, 56, bold = false)
      rise(64, 954, made & ". No graphics card.", 35, White, ff, 60, bold = false))

# ---- 9: the end --------------------------------------------------------------------------------------------

var logo: Bitmap

proc finishScene(f: int): Bitmap =
  let ff = float(f)
  if logo == nil: logo = loadPicture(Shots / "logo.png")
  let cmd = "nimble install retroui"
  let typed = cmd[0 ..< int(float(cmd.len) * span(ff, 22, 58))]
  sheet(proc () =
    fill(rect(0, 0, W, H), color(0, 96, 98))
    let k = springy(ff / Fps * 1.7, 0.25)
    if logo != nil: drawBitmapTurned(logo, shape(1480.0, 540.0), shape(500.0, 540.0), 620 * k, 620 * k)
    let big = shape(178.0, 230.0)
    rise(shape(90, 60), shape(210, 900), "Retro", big, White, ff, 2)
    rise(shape(90, 60), shape(392, 1130), "Nim UI", big, White, ff, 5)
    let bx = shape(94, 66)
    let bar = rect(bx, shape(650, 1430), shape(880, 948), 92)
    if ff > 14:
      let u = outExpo(span(ff, 14, 28))
      fill(rect(bar.x, bar.y, int(float(bar.w) * u), bar.h), Ink)
      say(bx + 28, bar.y + 18, "$ " & typed, 50, Sun, mono = true)
      if ff < 60 or (f div 15) mod 2 == 0:
        fill(rect(bx + 32 + textWidth("$ " & typed, face(50, true, true)), bar.y + 22, 24, 48), Sun)
    rise(bx, shape(800, 1580), "github.com/foxoman/retroui", shape(46.0, 60.0), White, ff, 62)
    rise(bx, shape(866, 1664), "Sultan Al Isaiee, @foxoman. MIT license.", shape(34.0, 42.0), White, ff, 66, bold = false))

# ---- the sound ------------------------------------------------------------------------------------------------

proc soundtrack(): string =
  ## The film's sound, as a WAV file's bytes.
  const Bar = 4 * Beat             # frames
  startSound(sec(Total) + 0.5)
  var rnd = initRand(1992)
  # D, B minor, G, A: a bar each
  const Chords = [[62, 66, 69, 73, 76], [59, 62, 66, 69, 73], [55, 59, 62, 66, 69], [57, 61, 64, 69, 71]]
  const Roots = [38, 35, 31, 33]
  proc bar(s: Part): int = startOf(s) div Bar
  let bars = Total div Bar
  for b in 0 ..< bars:
    let t = float(b * 4)
    let ch = Chords[b mod 4]
    let root = float(Roots[b mod 4])
    let last = b >= bars - 1
    # -- the arpeggio that is there from the first key to the end
    let lead = if b < bar(looks): tPulse
               elif b < bar(schemes): [tSquare, tTri, tSine, tSaw, tBell, tGlass][b - bar(looks)]
               elif b in bar(floppy) .. bar(floppy) + 2: tPulse
               elif b >= bar(reveal) and b < bar(finish): tPulse
               elif b in bar(daftar) ..< bar(jamra): tGlass
               elif b in bar(jamra) ..< bar(ramsa): tTri
               elif b in bar(ramsa) ..< bar(playing): tSaw
               elif b in bar(playing) ..< bar(everywhere): tSquare
               else: tBell
    if not last and b != bar(floppy):
      const Walk = [0, 2, 4, 3, 1, 3, 4, 2]
      for i in 0 .. 7:
        if b < 2 and i mod 2 == 1: continue
        let m = float(ch[Walk[(i + b) mod 8]] + 12)
        let loud = (case lead
                    of tSquare: 0.055
                    of tPulse: 0.06
                    of tSaw: 0.07
                    of tTri: 0.13
                    of tSine: 0.15
                    of tBell: 0.10
                    of tGlass: 0.12) * (if i mod 4 == 0: 1.15 else: 0.85) * (if b < 2: 2.6 elif b < bar(looks): 1.9 else: 1.8)
        play(t + float(i) * 0.5, 0.4, m, loud, lead, cut = 5200, cutTo = 900, decay = 0.2, pan = (if i mod 2 == 0: -0.35 else: 0.35),
             room = 0.45)
    if b in bar(schemes) ..< bar(rows):
      for i in 0 .. 15:
        play(t + float(i) * 0.25, 0.2, float(ch[i mod 5] + 24), 0.05 + 0.003 * float(i + 16 * (b - bar(schemes))), tSquare,
             cut = 3000 + 180 * float(i + 16 * (b - bar(schemes))), decay = 0.09, pan = sin(float(i)) * 0.6, room = 0.4)
    # -- the chord under it
    let soft = b < bar(looks) or b in bar(qaws) ..< bar(jamra) or b in bar(reveal) ..< bar(finish)
    if b >= 2 and b != bar(floppy):
      for k, m in ch:
        let mm = float(if m < 60: m + 12 else: m)
        for side in [-1.0, 1.0]:
          play(t, (if last: 7.0 else: 3.9), mm, (if soft: 0.046 else: 0.034), tSaw, cut = (if soft: 2100.0 else: 1700.0),
               attack = (if last: 0.01 else: 0.25), decay = (if last: 1.8 else: 6.0), sustain = (if last: 0.0 else: 0.7), release = 0.35,
               pan = side * 0.7, detune = side * 0.07, room = 0.5)
    # -- the tune, where the drums are
    if b in bar(looks) ..< bar(schemes) or b in bar(rows) ..< bar(qaws) or b in bar(jamra) ..< bar(floppy) or
       b in bar(floppy) + 1 ..< bar(reveal) or b in bar(finish) ..< bars - 1:
      const Tune = [[(0.0, 81), (0.75, 78), (1.5, 76), (2.0, 78)], [(0.0, 78), (0.75, 76), (1.5, 74), (2.0, 73)],
                    [(0.0, 74), (0.75, 76), (1.5, 78), (2.0, 81)], [(0.0, 79), (0.75, 78), (1.5, 76), (2.5, 76)]]
      for k, (at, m) in Tune[b mod 4]:
        let long = if k == 3: 1.7 else: 0.6
        if b in bar(floppy) .. bar(reveal): play(t + at, long, float(m), 0.075, tSquare, cut = 4200, decay = 0.5, room = 0.4)
        else:
          play(t + at, long, float(m), 0.15, tTri, decay = 0.7, sustain = 0.2, room = 0.5, pan = 0.1)
          play(t + at, long, float(m), 0.05, tBell, decay = 0.5, room = 0.6, pan = -0.1)
    # -- the bass
    if b in 2 ..< bar(looks) or soft:
      if b >= 2: play(t, 3.6, root, 0.085, tSine, attack = 0.02, decay = 3.0, sustain = 0.6, room = 0.0)
    elif last: play(t, 6.0, root, 0.13, tSine, attack = 0.005, decay = 2.4, room = 0.05)
    elif b != bar(floppy):
      for i, st in [0.0, 0.75, 1.5, 2.5, 3.0, 3.5]:
        let m = root + (if i == 3: 12.0 elif i == 5: 7.0 else: 0.0)
        play(t + st, 0.42, m, 0.085, tSine, attack = 0.004, decay = 0.4, sustain = 0.3, room = 0.0)
        play(t + st, 0.36, m + 12, 0.15, tSaw, cut = 1900, cutTo = 420, decay = 0.18, room = 0.02)
    # -- the drums
    let groove = b in bar(looks) ..< bar(schemes) or b in bar(rows) ..< bar(qaws) or b in bar(jamra) ..< bar(floppy) or
                 b in bar(floppy) + 1 ..< bar(reveal) or b in bar(finish) ..< bars - 1
    for i in 0 .. 3:
      let at = sec(b * Bar + i * Beat)
      if groove or (b in bar(schemes) ..< bar(rows) and i mod 2 == 0) or (last and i == 0): thump(at, 0.40, 150, 50, 0.12)
      if groove and i mod 2 == 1:
        noise(at, 0.22, 0.62, 1000, 9000, decay = 0.07, room = 0.35)
        noise(at + 0.012, 0.1, 0.25, 900, 7000, decay = 0.03, room = 0.2, seed = 9)
      if groove or b in 4 ..< bar(looks) or soft and b >= 4:
        noise(at + 0.25, 0.09, (if groove: 0.42 else: 0.20), 7000, 17000, decay = 0.03, pan = 0.25, seed = 3)
      if groove:
        for q in 0 .. 3: noise(at + float(q) * 0.125, 0.04, 0.16, 8000, 17000, decay = 0.012, pan = -0.3, seed = 4 + q)
    if b == bar(rows) - 1:
      for i in 0 .. 15: noise(sec(b * Bar) + float(i) * 0.125, 0.12, 0.05 + 0.02 * float(i), 700, 8000, decay = 0.05, room = 0.2, seed = i)
  # -- what is seen is heard: keys, clicks, wipes
  planTyping()
  for f in 0 .. lineEnd[^1]:
    if keysAt(f):
      noise(sec(f) + rnd.rand(0.012), 0.03, 0.16 + rnd.rand(0.07), 1200 + rnd.rand(700.0), 5200, decay = 0.006, pan = rnd.rand(0.4) - 0.5,
            room = 0.12, seed = f)
      noise(sec(f) + 0.004, 0.05, 0.13, 180, 620, decay = 0.012, pan = -0.2, room = 0.08, seed = f + 1)
  proc click(f: int; pan = 0.2) =
    noise(sec(f), 0.02, 0.5, 1800, 7000, decay = 0.004, pan = pan, seed = f)
    noise(sec(f), 0.03, 0.4, 300, 1100, decay = 0.008, pan = pan, seed = f + 2)
  for f in [229, 231, 233, 235, 274, 280]: click(f)
  for f in [240, 245, 250]: noise(sec(f), 0.03, 0.3, 1500, 5200, decay = 0.007, seed = f)
  proc chime(f: int; notes: openArray[int]; amp = 0.12; gap = 0.18; tone = tBell) =
    for i, m in notes: play(sec(f) * 2 + float(i) * gap, 0.9, float(m), amp, tone, decay = 0.35, room = 0.6)
  chime(lineEnd[5] - 2, [74, 81], 0.10, 0.12, tTri)
  chime(275, [78, 85], 0.13, 0.2)
  proc whoosh(f: int; amp = 0.3; len = 0.42) =
    noise(sec(f) - len * 0.45, len, amp, 300, 900, 500, 5200, attack = len * 0.5, decay = 0.12, room = 0.3, seed = f)
  whoosh(startOf(looks), 0.36, 0.6)
  for k in 0 .. 5:
    if k > 0: whoosh(startOf(looks) + k * Bar + 4, 0.26)
    click(startOf(looks) + k * Bar + 2 * Beat, 0.4)
  noise(sec(startOf(looks)) - 1.0, 1.0, 0.2, 500, 1500, 3000, 12000, attack = 0.95, decay = 0.05, room = 0.3)
  noise(sec(startOf(rows)) - 1.9, 1.9, 0.22, 500, 1500, 3000, 13000, attack = 1.8, decay = 0.05, room = 0.3)
  for s in [charts21, real]: whoosh(startOf(s), 0.2, 0.3)
  # -- the apps: one sound for each thing that is done in them, none for a cut
  for i in 0 .. 4: cue(sec(startOf(real) + 12 + i * 4), cPop, pan = float(i - 2) * 0.2)
  cue(sec(startOf(qaws) + 146), cSlide, 1.3)
  cues(startOf(daftar), [click(22, ""), click(92, "")])
  cue(sec(startOf(daftar) + 36), cPage, 1.3)
  cue(sec(startOf(daftar) + 96), cDone, 0.8)
  cues(startOf(jamra), [click(30, ""), turn(78, "", 6, 6), click(135, "")])
  cue(sec(startOf(jamra) + 34), cOpen)
  cue(sec(startOf(jamra) + 139), cDone, 0.8)
  for f in [65, 149]:
    cues(startOf(playing), [click(f, "")])
    cue(sec(startOf(playing) + f + 4), cSlide)
  for f in 0 .. 47:
    if f mod 2 == 0: noise(sec(startOf(rows) + 6 + f), 0.02, 0.06 + 0.10 * float(f) / 47, 2600, 9000, decay = 0.004, seed = f, pan = 0.3)
  for k in 0 .. 5: chime(startOf(everywhere) + k * 2 * Beat, [[74, 78, 81, 83, 86, 90][k]], 0.13, tone = tGlass)
  whoosh(startOf(everywhere) + 12 * Beat, 0.24)
  for i in 0 .. 4:
    let f = startOf(floppy) + 6 + i * 6
    noise(sec(f), 0.16, 0.34, 700, 4200, 1600, 8000, decay = 0.05, pan = 0.1, room = 0.25, seed = i)
    thump(sec(f) + 0.03, 0.5, 190 - 14 * float(i), 74 - 5 * float(i), 0.12, ducks = false)
  play(float(startOf(floppy) + 40) / Beat, 1.4, 38, 0.10, tSine, decay = 0.8, room = 0.2)
  chime(startOf(floppy) + 36, [74, 78, 81, 86], 0.16, 0.12)
  # (the disk lands; its shutter slides over and back)
  let fl = startOf(floppy) + 4 * Beat
  thump(sec(fl + 5), 0.7, 170, 52, 0.14)
  noise(sec(fl + 5), 0.08, 0.5, 800, 4200, decay = 0.02, room = 0.25)
  noise(sec(fl + 40), 0.16, 0.22, 2600, 7800, attack = 0.03, decay = 0.09, seed = 5)
  noise(sec(fl + 60), 0.05, 0.42, 1200, 6500, decay = 0.012, seed = 6)
  whoosh(startOf(reveal) + 20, 0.24, 0.8)
  noise(sec(startOf(finish)) - 1.4, 1.4, 0.2, 500, 1500, 3000, 12000, attack = 1.3, decay = 0.05, room = 0.3)
  for i in 0 .. 21:
    noise(sec(startOf(finish) + 22) + float(i) * 36 / 22 / Fps, 0.03, 0.2, 1500, 5200, decay = 0.006, seed = i, room = 0.1)
  chime(startOf(finish) + 62, [81, 86, 90], 0.12, 0.25)
  endSound()

# ---- the film ------------------------------------------------------------------------------------------------

proc part(s: Part): proc (f: int): Bitmap =
  ## The scene's frames, one in eight of them kept for the player at the end.
  let draw = [code: codeScene, looks: looksScene, schemes: schemesScene, rows: rowsScene, charts21: chartsScene,
              real: realScene, qaws: qawsScene, daftar: daftarScene, jamra: jamraScene, ramsa: ramsaScene,
              playing: playingScene, everywhere: everywhereScene, floppy: floppyScene,
              reveal: revealScene, finish: finishScene][s]
  result = proc (f: int): Bitmap =
    result = draw(f)
    let at = startOf(s) + f
    if s < reveal and at mod 8 == 0: keep(result, at div 8)

var scenes: seq[Scene]
for s in Part: scenes.add scene($s, Beats[s], part(s))
runFilm("Retro Nim UI", scenes, soundtrack)
