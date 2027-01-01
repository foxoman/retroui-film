## A film to start your own from: Tally's, 25 seconds, wide and tall.
##
##   nim c -d:release -d:useMalloc -d:retroNoSystemFont starter.nim
##   ./starter make tally.mp4
##   ./starter make tally-tall.mp4 --tall
##
## For an app of yours: import it in place of `tally`, call its frame where `tallyFrame` is, then
## change the words, the colors and what the hand does.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net -- sultan@foxoman.net

import retroui, studio
import tally                                   # <- your app

const
  Name = "Tally"
  Says = "Pack once. Forget nothing."
  Where = "example.com/tally"
  Back = color(22, 58, 104)
  Words = color(255, 255, 255)
  Bright = color(255, 214, 64)

proc title(f: int): Bitmap = sheet(proc () =
  fill(rect(0, 0, W, H), Back)
  rise(shape(90, 60), shape(330, 620), Name, 260, Bright, float(f), 2)
  rise(shape(100, 66), shape(660, 950), Says, shape(76.0, 66.0), Words, float(f), 10))

# what is done in the app: at which frame, on which control (its label), and what is typed
const Does = [click(40, "Something to bring"), write(52, "Sunglasses"), click(100, "Add"), click(150, "Charger"),
              click(190, "Sunglasses")]

proc inUse(f: int): Bitmap =
  let (w, h) = shape((920, 700), (960, 760))
  let at = hand(f, w, h, Does)
  let pic = filmWindow("app", Name, w, h, lookGlass, GlassLight, 300, proc () = tallyFrame())
  discard rounded(pic, 30)
  sheet(proc () =
    fill(rect(0, 0, W, H), Back)
    let r = rect(shape(910, 60), shape(190, 640), w, h)
    shadowed(r, 30)
    drawBitmap(r, pic)
    let (x, y) = shape((90, 330), (60, 180))
    rise(x, y, "Type it.", 150, Words, float(f), 6, 112)
    rise(x, y, "Tick it.", 150, Words, float(f), 126)
    pointer(float(r.x) + at.x, float(r.y) + at.y, at.down))

proc closer(f: int): Bitmap =
  # the same window lying down, the camera near it and drifting: sharp at the boxes, soft away from them
  let pic = filmWindow("app", Name, 1380, 1050, lookGlass, GlassLight, 450, proc () = tallyFrame())
  let t = float(f) / 119
  let shot = shoot(pic, lerp(view(0.36, 0.34, 1.35, tilt = 44, turn = -20), view(0.31, 0.32, 1.6, tilt = 44, turn = -20), t), Back,
                   focus = (0.12, 0.34), depth = 28, fog = 0.5, radius = 45)
  sheet(proc () =
    drawBitmap(rect(0, 0, W, H), shot)
    veil(Back, 1 - outCubic(span(float(f), 0, 12)))
    caption("What is packed stays ticked.", float(f), 14, 112))

proc onPhone(f: int): Bitmap =
  # (`touch`: the sizes a finger needs; `em`: a phone's text)
  let pic = pass(480, 960, lookGlass, GlassDark, 155, proc () = tallyFrame(), touch = true, em = 16)
  discard rounded(pic, 48)
  sheet(proc () =
    fill(rect(0, 0, W, H), Bright)
    let r = rect(shape(1180, 300), shape(60, 640) + int((1 - outExpo(span(float(f), 0, 16))) * 900), 480, 960)
    shadowed(r, 60)
    roundRect(inset(r, -14), 62, color(12, 14, 18))
    drawBitmap(r, pic)
    rise(shape(90, 60), shape(330, 180), "And on", 150, Back, float(f), 4)
    rise(shape(90, 60), shape(490, 340), "a phone.", 150, Back, float(f), 7))

proc finish(f: int): Bitmap = sheet(proc () =
  fill(rect(0, 0, W, H), Back)
  rise(shape(90, 60), shape(330, 700), Name, 260, Bright, float(f), 2)
  rise(shape(100, 66), shape(660, 1030), Where, shape(64.0, 60.0), Words, float(f), 12, bold = false))

let scenes = @[scene("title", 6, title), scene("use", 20, inUse), scene("closer", 8, closer), scene("phone", 8, onPhone), scene("finish", 8, finish)]

proc track(): string =
  ## Four chords round and round, a beat under them, and what the hand does.
  startSound(frames(scenes) / Fps + 0.5)
  let beats = frames(scenes) div Beat
  for b in 0 ..< beats:
    let chord = [[62, 66, 69], [59, 62, 66], [55, 59, 62], [57, 61, 64]][b div 4 mod 4]
    for i in 0 .. 1: play(float(b) + i / 2, 0.4, float(chord[(b + i) mod 3] + 12), 0.16, tTri, room = 0.5)
    if b mod 4 == 0: play(float(b), 3.8, float(chord[0] - 24), 0.14, tSine, decay = 2.0)
    if b in 6 ..< beats - 4: thump(sec(b * Beat), 0.4)
  cues(startOf(scenes, "use"), Does)
  cue(sec(startOf(scenes, "use") + 104), cDone)
  endSound()

runFilm(Name, scenes, track)
