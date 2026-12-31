# Make a film by hand, from an empty folder

You write a small Nim program, `myfilm.nim`. It draws your app, clicks in it, puts words beside it,
plays the music and gives the MP4. You look at single frames as you go, so you never wait for the
whole film to see a change. Plan an hour or two for a first film of 20 seconds.

1. [What you need](#1-what-you-need)
2. [The folder](#2-the-folder)
3. [Make the app easy to film](#3-make-the-app-easy-to-film)
4. [Decide what the film says](#4-decide-what-the-film-says)
5. [The first scene: words](#5-the-first-scene-words)
6. [The app in a scene](#6-the-app-in-a-scene)
7. [The hand: clicks and typing](#7-the-hand-clicks-and-typing)
8. [The tall film](#8-the-tall-film)
9. [The sound](#9-the-sound)
10. [The film](#10-the-film)
11. [Show it](#11-show-it)

Then [every call](#every-call), [what makes it look right](#what-makes-it-look-right) and
[when it goes wrong](#when-it-goes-wrong).

## 1. What you need

| System | |
|---|---|
| Debian, Ubuntu | `sudo apt install git gcc ffmpeg libx11-6`, and Nim from [nim-lang.org](https://nim-lang.org/install.html) (`apt`'s is too old) |
| macOS | `xcode-select --install`, then `brew install nim ffmpeg` |
| Windows | Nim from [nim-lang.org](https://nim-lang.org/install.html), then `winget install ffmpeg` |
| Android | Termux: `pkg install git nim clang ffmpeg libx11` ([more](termux.md)) |

Then, everywhere, `nimble install retroui`.

`nim --version` must say 2.4.4 or newer. No graphics card and no screen are used: the app is drawn
in memory. (On Linux and Android the kit still opens the library libX11 as it starts, so it has to
be installed.)

## 2. The folder

Your app's folder, with `studio.nim` copied beside the app:

```sh
git clone https://github.com/foxoman/retroui-film
cp retroui-film/studio.nim ~/myapp/
cd ~/myapp
```

No app yet? Copy `tally.nim` too and film that: this page does.

## 3. Make the app easy to film

The film runs your window's code itself, so that code has to be in a proc, and the app must start
only when it is run by itself:

```nim
import retroui

var
  things* = @[("Passport", true), ("Charger", false)]
  typed*: string

proc tallyFrame*() =              # what was inside `app`
  heading "Packing"
  row([-1, 0]):
    edit(typed, hint = "Something to bring")
    if button("&Add", isDefault = true): things.add (typed, false)
  for i in 0 ..< things.len:
    withId(i): checkbox(things[i][0], things[i][1])

when isMainModule:
  app "Tally", 360, 420: tallyFrame()
```

- **Data in variables marked `*`**, so the film can fill them. Use good examples: real words, no
  "test 1", nobody's private data.
  A name that Nim has too, such as `items`, is a bad one: in the film it is not clear which is meant.
- **Nothing to wait for.** A film does not wait for the network or a job: give it the data.
- **A label on every control**, as for a screen reader: the hand finds a control by its label.

An app made with something else can still be in a film, as pictures:
`let shot = loadPicture("app.png")` once, then `drawBitmap(rect(x, y, w, h), shot)`.

## 4. Decide what the film says

One idea in each scene, four words or fewer on the screen. This order works:

| Scene | Beats | Shows |
|---|---|---|
| title | 4 to 8 | the name, and what it is for in one line |
| in use | 16 to 24 | the one thing people will open it for, done from start to end |
| one more | 8 to 16 | what they do not expect: speed, a phone, the dark look, Arabic |
| the end | 8 | the name again, and where to get it |

Twenty to forty seconds is enough for an app. **A film has 30 frames in a second. A beat of the
music is 15 frames**, half a second: a scene of 8 beats is 4 seconds, frames 0 to 119.

## 5. The first scene: words

A scene is a proc that is given a frame's number, `f`, and gives back the picture of that frame.
Write `myfilm.nim`:

```nim
import retroui, studio

const
  Back = color(22, 58, 104)
  Bright = color(255, 214, 64)
  Words = color(255, 255, 255)

proc title(f: int): Bitmap = sheet(proc () =
  fill(rect(0, 0, W, H), Back)                                       # the whole page
  rise(90, 330, "Tally", 260, Bright, float(f), 2)                   # comes up at frame 2
  rise(100, 660, "Pack once. Forget nothing.", 76, Words, float(f), 10))

runFilm("Tally", @[scene("title", 6, title)])                        # 6 beats: 3 seconds
```

`rise` takes the place (`x`, `y` of its top left), the words, their height in pixels, the color,
`float(f)`, and the frame it comes at; one more number is the frame it leaves at. The wide film's
page is 1920 x 1080.

Build it and look at one frame:

```sh
nim c -d:release -d:useMalloc -d:retroNoSystemFont myfilm.nim
./myfilm still 40              # writes still-0040.png
```

(The first build takes some minutes, the next ones less. On Windows it is `myfilm still 40`.)

Change a number, build, look again. That is all there is to it: the rest of this page is more
things to draw.

## 6. The app in a scene

`filmWindow` gives your app in a window as a picture. Draw it on the page like any picture:

```nim
proc inUse(f: int): Bitmap =
  let pic = filmWindow("app", "Tally", 920, 700, lookGlass, GlassLight, 300, proc () = tallyFrame())
  discard rounded(pic, 30)
  sheet(proc () =
    fill(rect(0, 0, W, H), Back)
    let r = rect(910, 190, 920, 700)
    shadowed(r, 30)
    drawBitmap(r, pic)
    rise(90, 330, "Type it.", 150, Words, float(f), 6))
```

- `920, 700` is the picture's size in the film. `300` is the app's scale in percent, so the app
  has a window 920 / 3 = 306 units wide. 200 to 300: it has to be read on a phone.
- `lookGlass` with `GlassLight` or `GlassDark` is the look and its scheme. The others:
  `lookClassic` with `Classic`, `lookGloss` with `GlossLight`/`GlossDark`, `lookHarmony` with
  `HarmonyLight`/`HarmonyDark`, `lookWeb` with `WebLight`/`WebDark`, `lookLumen` with
  `LumenLight`/`LumenDark`.
- `rounded` cuts the corners as those looks have them; leave it out for `lookClassic`.
- A phone's screen, with no window round it: `pass(480, 960, lookGlass, GlassDark, 155,
  proc () = tallyFrame(), touch = true, em = 16)`.

Add `import tally` at the top and the scene at the end:

```nim
runFilm("Tally", @[scene("title", 6, title), scene("use", 20, inUse)])
```

**The app remembers.** What the hand does in one scene is still there in the next, as in life. But
`still` and `make FILE SCENE` draw one scene alone, without those before it. When a scene needs
certain data, set it as it begins:

```nim
  if f == 0: things = @[("Passport", true), ("Charger", false)]
```

## 7. The hand: clicks and typing

`hand` uses the app as a person would. Call it before the window, each frame, with what is to be
done and when. It gives back where the pointer is, for you to draw:

```nim
proc inUse(f: int): Bitmap =
  let at = hand(f, 920, 700, [click(40, "Something to bring"), write(52, "Sunglasses"),
                              click(100, "Add")])
  let pic = filmWindow("app", "Tally", 920, 700, lookGlass, GlassLight, 300, proc () = tallyFrame())
  discard rounded(pic, 30)
  sheet(proc () =
    fill(rect(0, 0, W, H), Back)
    let r = rect(910, 190, 920, 700)
    shadowed(r, 30)
    drawBitmap(r, pic)
    rise(90, 330, "Type it.", 150, Words, float(f), 6)
    pointer(float(r.x) + at.x, float(r.y) + at.y, at.down))
```

- `click(40, "Add")`: the pointer sets off at frame 24, presses the control called Add at frame 40
  and lets go at 45. So the first click is at frame 20 or later, and two clicks are 22 frames or
  more apart.
- `write(52, "Sunglasses")` types into what was clicked last, a letter each two frames: ten letters
  are 20 frames.
- The name is the control's label without its `&`, a text box's label or its hint. A wrong name
  stops the film and lists the names that are there. Only what is in view can be clicked.
- The two sizes, `920, 700`, are the window's, the same as in `filmWindow`.

Turning a mouse's wheel, dragging, a key: `send` and `whereIs`, in [every call](#every-call).

## 8. The tall film

The same program draws both. With `--tall` the page is 1080 x 1920, and `shape(wide, high)` gives
its second value:

```nim
  let (w, h) = shape((920, 700), (960, 760))                 # the window's size
  ...
    let r = rect(shape(910, 60), shape(190, 640), w, h)      # its place
    rise(shape(90, 60), shape(330, 180), "Type it.", 150, Words, float(f), 6)
```

```sh
./myfilm still 40 200 --tall
```

It is not the wide film cut: words on top, the window under them. Phone apps lay their buttons
over the foot, so nothing that must be read goes there.

## 9. The sound

A proc that plays into silence and gives the track. Notes are at beats, noises and drums at
seconds; `sec(frame)` turns a frame into seconds:

```nim
let scenes = @[scene("title", 6, title), scene("use", 20, inUse)]

proc track(): string =
  startSound(frames(scenes) / Fps + 0.5)
  let beats = frames(scenes) div Beat
  for b in 0 ..< beats:
    let chord = [[62, 66, 69], [59, 62, 66], [55, 59, 62], [57, 61, 64]][b div 4 mod 4]
    play(float(b), 0.4, float(chord[b mod 3] + 12), 0.16, tTri, room = 0.5)   # a melody
    if b mod 4 == 0: play(float(b), 3.8, float(chord[0] - 24), 0.14, tSine, decay = 2.0)
    if b in 6 ..< beats - 4: thump(sec(b * Beat), 0.4)                        # a drum
  for f in [40, 100]:                                                         # the clicks
    noise(sec(6 * Beat + f), 0.03, 0.5, 900, 6000, decay = 0.006)
  endSound()

runFilm("Tally", scenes, track)
```

Notes are MIDI numbers: 60 is the C in the middle of a piano, 72 the C above. The scene `use`
begins after 6 beats, so its click at frame 40 is heard at `6 * Beat + 40`.

Hear it alone: `./myfilm sound track.wav`. For music of your own, leave the third argument of
`runFilm` out and add the track after: `ffmpeg -i silent.mp4 -i music.mp3 -map 0:v -map 1:a -c:v copy
-shortest film.mp4`. Only music you may use.

## 10. The film

```sh
./myfilm plan                       # the scenes, and the frame each starts at
./myfilm still 40 160 300           # look at each scene once more, then with --tall
./myfilm make use.mp4 use           # one scene, with its part of the sound
./myfilm make film.mp4              # all of it
./myfilm make film-tall.mp4 --tall
```

A small one for a chat or a README, under 10 MB:

```sh
ffmpeg -i film.mp4 -vf scale=1280:-2 -crf 23 -c:a aac -b:a 112k -movflags +faststart film-small.mp4
```

## 11. Show it

- **In a README** GitHub plays a video only when it is uploaded through its own editor: open the
  README on github.com, press the pencil, drag the small film (10 MB at most on a free plan) into
  the text, commit. A GIF that links to the film needs no upload:
  `ffmpeg -i film.mp4 -vf "fps=10,scale=560:-2" film.gif`.
- **Made by GitHub itself.** Copy [film-for-your-app.yml](film-for-your-app.yml) to
  `.github/workflows/film.yml` in your repository and put your film's name in it. Then each push
  draws the film again, and a version tag puts it on a release:
  `git tag v1.0 && git push origin main v1.0`. The newest is always at
  `https://github.com/YOU/YOURS/releases/latest/download/myfilm.mp4`.

## Every call

**The program**

| | |
|---|---|
| `scene(name, beats, draw)` | a scene for the list; `draw` is your proc |
| `runFilm(title, scenes, sound)` | the last line: gives your program its commands `make`, `still`, `plan`, `sound`, `time`, `--tall` |
| `frames(scenes)` | how many frames they are together |
| `W`, `H`, `tall()`, `shape(wide, high)` | the page's size; is this the tall film; one value for each |
| `Fps`, `Beat`, `sec(frame)` | 30; 15 frames; a frame as seconds |

**Pictures**

| | |
|---|---|
| `sheet(body)` | the film's page, `W` by `H`, as a picture: what a scene gives back |
| `filmWindow(key, title, w, h, look, theme, scale, body)` | your app in a window. `key` is any word, one for each window |
| `pass(w, h, look, theme, scale, body, touch = false, em = 12.0)` | your app with no window round it |
| `rounded(pic, radius)`, `shadowed(r, radius, strength = 0.35)` | its corners cut; a shadow, drawn before it |
| `drawBitmap(r, pic)`, `fill(r, color)`, `roundRect(r, radius, color)` | the kit's own drawing, all of which works in a `sheet` |

`filmWindow` and `pass` are called outside `sheet`, before it.

**Words**

| | |
|---|---|
| `rise(x, y, words, px, color, f, at, until = never, bold = true, mono = false)` | comes up at one frame, leaves at another |
| `say(x, y, words, px, color, bold = true, mono = false)` | words that are just there |
| `widthOf(words, px, bold = true, mono = false)` | how wide they are: to center, `(W - widthOf("Tally", 260)) div 2` |

**Movement.** `span(f, a, b)` is 0 before frame `a`, 1 after `b`, and the way there between. Put it in a
curve, and that in `lerp`: `lerp(1920, 910, outExpo(span(float(f), 0, 16)))` slides something in
from the right in 16 frames.

| | |
|---|---|
| `outExpo`, `outCubic` | quick, then slowing: things that come in |
| `inOut` | slow, quick, slow: things that go from one place to another |
| `springy(t, bounce = 0.35)` | a little past its place and back |
| `lerp(a, b, t)`, `fade(color, a)` | between two numbers; a color seen through, 0 to 1 |

**The hand**

| | |
|---|---|
| `hand(f, w, h, steps)` | does the steps; gives `x`, `y`, `down` |
| `click(at, name)`, `write(at, text)` | the steps |
| `pointer(x, y, down)` | the arrow, drawn in a `sheet` |
| `whereIs(name)` | the middle of a control, in the window drawn last |
| `send(kind, x, y, clicks = 1, wheel = 0)` | the mouse yourself, before the window: `send(MouseWheelEvent, x, y, wheel = -1)` turns the wheel down (move there first), `MouseDownEvent`, `MouseMoveEvent` and `MouseUpEvent` drag, `clicks = 2` is a double click |
| `typeText(words)` | words at once into what was clicked |

**Sound**, between `startSound(seconds)` and `endSound(fade = 1.2)`

| | |
|---|---|
| `play(at, len, midi, amp, tone)` | a note, `at` and `len` in beats, `amp` 0 to 1. Tones: `tSquare`, `tPulse`, `tTri`, `tSaw`, `tSine`, `tBell`, `tGlass`. By name: `decay`, `sustain`, `room` (echo), `pan` (-1 to 1), `cut` (duller when lower) |
| `noise(seconds, len, amp, low, high)` | a hiss between two pitches: a click, a key, a wipe |
| `thump(seconds, amp)` | a drum; the notes duck under it |

## What makes it look right

- **Things happen on the beat**: frames that are multiples of 15.
- **Big type**: 100 to 200 for a headline, never under 36. Look at a still on your phone.
- **Room at the edges**: nothing nearer than 60 pixels.
- **Rest after each action**: a second to see what the click did.
- **Say only what is true**, and measure the numbers.

## When it goes wrong

| It says, or shows | |
|---|---|
| `cannot open file: retroui` | `nimble install retroui` |
| `cannot open file: studio` | `studio.nim` is not beside your film |
| `could not load: libX11.so` | Linux: `sudo apt install libx11-6`; Termux: `pkg install libx11` |
| `ffmpeg is not installed` | see [what you need](#1-what-you-need); `still` and `plan` work without it |
| `no control is called "Save" here. There are: ...` | take a name from that list. An empty list: the click is before frame 17, or the window is drawn after `sheet` |
| `expression 'items' has no type (or is ambiguous)` | your variable has a name of Nim's or the kit's: write `tally.items`, or rename it |
| the click does nothing | `hand`'s `w` and `h` are not the window's; or something is open over the control |
| the typing goes nowhere | click the text box first, 12 frames before `write` |
| the app opens a window of its own | its `app` line is not under `when isMainModule` |
| words run off the page | `widthOf(words, px)` says how wide they are |
| a scene looks different alone | it needs what an earlier one did: set its data at `f == 0` |
| another film's window is in this one | two windows with the same `key` |
