# The Retro Nim UI film

A film about [Retro Nim UI](https://github.com/foxoman/retroui) that is itself a Retro Nim UI app:
the windows in it are real windows, the pointer really clicks them, the music is worked out in Nim.
No video editor. **The same studio makes a film for your app**: [how](#a-film-for-your-own-app).

<p align="center">
  <a href="https://github.com/foxoman/retroui-film/releases/latest/download/retroui-film.mp4"><img src="docs/film.gif" width="560" alt="The film, wide: code being typed becomes a window, six looks, 43 color schemes, a grid of 100,000 rows, whole apps, a floppy disk"></a>
  <a href="https://github.com/foxoman/retroui-film/releases/latest/download/retroui-film-tall.mp4"><img src="docs/film-tall.gif" width="177" alt="The same film made tall, for phones"></a>
</p>

| Download, with sound | |
|---|---|
| [retroui-film.mp4](https://github.com/foxoman/retroui-film/releases/latest/download/retroui-film.mp4) | 1920 x 1080: YouTube, a website, a talk |
| [retroui-film-tall.mp4](https://github.com/foxoman/retroui-film/releases/latest/download/retroui-film-tall.mp4) | 1080 x 1920: Shorts, Reels, a phone's status |
| [retroui-film-small.mp4](https://github.com/foxoman/retroui-film/releases/latest/download/retroui-film-small.mp4) | 1280 x 720, under 10 MB: a chat, a README |

## Make it

You need [Nim](https://nim-lang.org) 2.4.4 or newer, a C compiler and ffmpeg. No graphics card, no screen.

```sh
nimble install retroui
git clone https://github.com/foxoman/retroui-film && cd retroui-film
nim c -d:release -d:useMalloc -d:retroNoSystemFont film.nim

./film make film.mp4                # 68 seconds of film, in about a minute
./film make film-tall.mp4 --tall    # for phones
```

`sh make.sh` makes and checks all of them in `out/`, as GitHub does.

| File | |
|---|---|
| `film.nim` | this film: its scenes from first to last, then its sound |
| `studio.nim` | what any film needs: the window in memory, the hand, type that moves, the synthesizer, ffmpeg |
| `starter.nim` | a film of 21 seconds to start yours from |
| `tally.nim` | the small app it films |
| `shots/` | pictures of whole apps, for the wall in the middle |

## Change it

Look at one frame, then one scene, then make the film again:

```sh
./film plan                         # the scenes, and the frame each starts at
./film still 440 1540 --tall        # those frames as still-0440.png, still-1540.png
./film make looks.mp4 looks         # one scene, with its part of the sound
```

There are 30 frames in a second and 15 in a beat of the music.

| To change | In `film.nim` |
|---|---|
| words | the `rise` and `say` lines of the scene: place, words, height in pixels, color |
| when words come and go | the numbers at the end of `rise`: the frame they come at, the frame they leave at |
| how long a scene lasts | its number in `Beats`; the sound follows |
| the order, a scene less | the names in `Part`, and `Beats` in the same order |
| colors | `Teal`, `Navy`, `Sun`... at the top, `LookCards` for the looks' scene |
| where things are | `shape(wide, high)`: the first for the wide film, the second for the tall one |
| the music | `soundtrack`: `Chords` and `Tune` are a bar each, notes as MIDI numbers |
| the apps on the wall | `shots/`, and `hangAll`. Any retroui app takes its own picture: `RETRO_SIZE=1900x1240 RETRO_SCALE=170 RETRO_SCRIPT="wait:3" RETRO_SNAPSHOT=app.png ./app` |

## A film for your own app

For an app made with Retro Nim UI. `starter.nim` is a whole one in 80 lines; copy it and `studio.nim`
beside your app and change it step by step.

### 1. Make the app easy to film

Put the code of the window in a proc, and start the app only when it is run by itself:

```nim
proc myFrame*() =
  heading "Packing"
  ...

when isMainModule:
  app "Tally", 360, 420: myFrame()
```

Keep what it shows in variables (`items*`), so the film can fill them with good examples: real
words, no "test 1", nobody's private data. A film does not wait for the network or a job: give it
the data. Every control needs its label, as for a screen reader: that is how the hand finds it.

### 2. Decide what it says

One idea in each scene, four words or fewer on the screen. This order works:

| Scene | Beats | Shows |
|---|---|---|
| title | 4 to 8 | the name, and what it is for in one line |
| in use | 16 to 24 | the one thing people will open it for, done from start to end |
| one more | 8 to 16 | what they do not expect: speed, a phone, the dark look, Arabic |
| the end | 8 | the name again, and where to get it |

Twenty to forty seconds is enough for an app.

### 3. Film it

```nim
proc inUse(f: int): Bitmap =                      # its frame f, from 0
  let at = hand(f, 920, 700, [click(40, "Something to bring"), write(52, "Sunglasses"),
                              click(100, "Add")])
  let pic = filmWindow("app", "Tally", 920, 700, lookGlass, GlassLight, 300, proc () = myFrame())
  sheet(proc () =
    fill(rect(0, 0, W, H), color(22, 58, 104))
    drawBitmap(rect(910, 190, 920, 700), pic)
    rise(90, 330, "Type it.", 150, color(255, 255, 255), float(f), 6)
    pointer(910 + at.x, 190 + at.y, at.down))

runFilm("Tally", @[scene("use", 20, inUse)])
```

| Call | What it does |
|---|---|
| `hand(f, w, h, steps)` | uses the app: `click(40, "Add")` presses the control labelled Add at frame 40, `write(52, "...")` types. A name that is not there: it says which are |
| `filmWindow(key, title, w, h, look, theme, scale, body)` | your app in a window, as a picture. `scale` 200 to 300: it has to be read on a phone |
| `pass(w, h, look, theme, scale, body, touch = true, em = 16)` | your app with no frame round it: a phone's screen |
| `sheet(body)` | the film's own page, `W` by `H`: what you draw, and those pictures laid on it |
| `rise(x, y, words, px, color, f, from, until)` | words that come up at one frame and leave at another |
| `shape(wide, high)` | one value for the wide film, another for the tall one |
| `span(f, a, b)` in `inOut`, `outExpo`, `springy` | 0 to 1 from frame `a` to `b`, moving as things move |
| `play`, `noise`, `thump` | a note, a hiss or a click, a drum; between `startSound` and `endSound` |
| `runFilm(title, scenes, sound)` | the program: `make`, `still`, `plan`, `sound`, `time`, `--tall` |

What makes it look right:

- **Things happen on the beat**: frames that are multiples of 15.
- **Big type**: 100 to 200 for a headline, never under 36. Look at a still on your phone.
- **Rest after each action**: a second to see what the click did.
- **The tall film is not the wide one cut**: words on top, the window under them. Phone apps lay
  their buttons over the foot, so nothing that must be read goes there.
- **Say only what is true**, and measure the numbers.

### 4. Show it

- **In a README** GitHub plays a video only when it is uploaded through its own editor: open the
  README on github.com, press the pencil, drag the small film (10 MB at most on a free plan) into the
  text, commit. A GIF that links to the film, as on this page, needs no upload: `sh make.sh gif`.
- **By itself on GitHub**: copy `.github/workflows/film.yml` and `make.sh`, and put your names in.
  Each push draws the film again; `git tag v1.0 && git push origin v1.0` puts it on a release.

An app made with something else can still be in a film, as pictures: `loadPicture("app.png")` and
`drawBitmap`.

## License

MIT: use the studio for any film. The names of the systems and tools shown belong to their owners.

Developed by **Sultan Al Isaiee [@foxoman](https://github.com/foxoman)** --
[www.foxoman.net](https://www.foxoman.net)
