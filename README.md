# The Retro Nim UI film

A film about [Retro Nim UI](https://github.com/foxoman/retroui) that is itself a Retro Nim UI app:
the windows in it are real windows, the pointer really clicks them, the music is worked out in Nim.
Five real apps made with the kit are in it: [Qaws](https://github.com/foxoman/qaws), [Daftar](https://github.com/foxoman/daftar),
[Jamra](https://github.com/foxoman/Jamra), [Ramsa TV](https://github.com/foxoman/ramsa) and
[Now Playing](https://github.com/foxoman/nowplaying). No video editor. **The same studio makes a film for your app**: [how](#a-film-for-your-own-app).

<p align="center">
  <a href="https://github.com/foxoman/retroui-film/releases/latest/download/retroui-film.mp4"><img src="docs/film.gif" width="560" alt="The film, wide: code being typed becomes a window, six looks, 43 color schemes, a grid of 100,000 rows, five real apps, a floppy disk"></a>
  <a href="https://github.com/foxoman/retroui-film/releases/latest/download/retroui-film-tall.mp4"><img src="docs/film-tall.gif" width="177" alt="The same film made tall, for phones"></a>
</p>

| Download, with sound | |
|---|---|
| [retroui-film.mp4](https://github.com/foxoman/retroui-film/releases/latest/download/retroui-film.mp4) | 1920 x 1080: YouTube, a website, a talk |
| [retroui-film-tall.mp4](https://github.com/foxoman/retroui-film/releases/latest/download/retroui-film-tall.mp4) | 1080 x 1920: Shorts, Reels, a phone's status |
| [retroui-film-small.mp4](https://github.com/foxoman/retroui-film/releases/latest/download/retroui-film-small.mp4) | 1280 x 720, under 10 MB: a chat, a README |

## Make it

You need [Nim](https://nim-lang.org) 2.4.4 or newer, a C compiler and ffmpeg. No graphics card, no screen.
([Each system's commands](docs/guide.md#1-what-you-need); [a phone](docs/termux.md).)

```sh
nimble install retroui
git clone https://github.com/foxoman/retroui-film && cd retroui-film
nim c -d:release -d:useMalloc -d:retroNoSystemFont film.nim

./film make film.mp4                # 90 seconds of film, in a few minutes
./film make film-tall.mp4 --tall    # for phones
```

`sh make.sh` makes and checks all of them in `out/`, as GitHub does.

| File | |
|---|---|
| `film.nim` | this film: its scenes from first to last, then its sound |
| `studio.nim` | what any film needs: the window in memory, the hand, type that moves, the synthesizer, ffmpeg |
| `starter.nim` | a film of 25 seconds to start yours from |
| `tally.nim` | the small app it films |
| `filmmcp.nim` | the MCP server: an AI agent makes the film |
| `docs/` | [by hand](docs/guide.md), [with an agent](docs/mcp.md), [in Termux](docs/termux.md) |
| `takes/` | recordings of real apps, and the script that makes them from the apps' own code |
| `skills/retroui-film/` | the same for an AI agent, as a skill |
| `shots/` | the apps' published pictures and icons |

## Change it

Look at one frame, then one scene, then make the film again:

```sh
./film plan                         # the scenes, and the frame each starts at
./film still 440 1300 --tall        # those frames as still-0440.png, still-1300.png
./film make looks.mp4 looks         # one scene, with its part of the sound
./film contact                      # contact.png: three frames of each scene, side by side
./film check                        # words off the page, too small, gone too soon; a scene with no sound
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
| the apps | `Qaws`, `Daftar`, `Jamra`...: their words and colors; their `Scene` procs: what is filmed, and where the camera is |
| what is done in an app | the steps in `takes/*.nim`, then `APPS=~/apps RETROUI=~/retroui sh takes/make.sh stories` |

## A film for your own app

For an app made with Retro Nim UI, on Linux, macOS, Windows or a phone. There are two ways, and one can
go on where the other stopped: both end in a small Nim file beside your app.

| | By hand | With an AI agent (MCP) |
|---|---|---|
| You | write the film, look at frames, change it | say what the film is about, approve, look at the result |
| You need | Nim, ffmpeg, a text editor | those, and an agent that takes MCP servers: Claude Code, Claude Desktop, an editor's |
| All of it, step by step | **[docs/guide.md](docs/guide.md)** | **[docs/mcp.md](docs/mcp.md)** |

First, for both: the code of your window in a proc, the app started only when it is run by itself
([why, and how](docs/guide.md#3-make-the-app-easy-to-film)).

```nim
proc myFrame*() =
  heading "Packing"
  ...

when isMainModule:
  app "Tally", 360, 420: myFrame()
```

### By hand

`starter.nim` is a whole film in 90 lines. Copy it and `studio.nim` beside your app, import your app where
it says `tally`, call its frame where `tallyFrame` is, then change the words, the colors and what the hand
does:

```sh
cp starter.nim ~/myapp/myfilm.nim && cp studio.nim ~/myapp/ && cd ~/myapp
nim c -d:release -d:useMalloc -d:retroNoSystemFont myfilm.nim
./myfilm still 200                  # look at a frame, change, build, look again
./myfilm make film.mp4
```

A scene is a proc that draws its frame `f`. The hand finds your controls by their labels:

```nim
proc inUse(f: int): Bitmap =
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

**An app too large to call one proc of** is filmed from outside, as it runs, and nothing in it is changed:

```nim
from studio import nil
studio.recording("notes.mp4", 2560, 1600, 180, [studio.click(40, "New"), studio.write(60, "Milk")], dense = 2, touch = true)
include notes
```

Then `footage(beside"notes.mp4", f)` is its frame `f`, and `shoot` looks at it from close by: tilted, one thing sharp,
the rest soft. A phone's screen recording works the same way.

[The guide](docs/guide.md) goes from an empty folder to the film on GitHub: words, the app in a window or on
a phone, clicks and typing, the camera, the tall film, the music, every call, and what to do when something goes wrong.

### With an AI agent

`filmmcp.nim` is an MCP server. Through it the agent reads your app, writes the film, builds it, looks at its
frames as pictures, checks it, mends it, and makes the MP4:

```sh
nim c -d:release filmmcp.nim
claude mcp add film -- "$PWD/filmmcp" ~/myapp        # Claude Code; other agents: docs/mcp.md
```

> Make a 20 second film of the app in this folder with the film tools, wide and tall. Read the guide first.
> Show adding "Sunglasses" and ticking two things off. Look at frames of every scene before you make it.

[docs/mcp.md](docs/mcp.md) has the settings for each agent, a request to start from, each tool, how the agent
can also try the running app, and what to know about safety.

### On a phone, and by GitHub

- **[docs/termux.md](docs/termux.md)**: make a film in Termux, and put yours on GitHub from there.
- **[docs/film-for-your-app.yml](docs/film-for-your-app.yml)**: GitHub draws your film on each push and puts it on
  a release at each version tag. Copy it to `.github/workflows/film.yml`.

## License

MIT: use the studio for any film. The names of the systems and tools shown belong to their owners.

The close, tilted shots with one thing in focus are after [showcase-ui](https://github.com/noemuch/skills) by
Noé Chagué, a skill that films web pages so. None of its code is here.

Developed by **Sultan Al Isaiee [@foxoman](https://github.com/foxoman)** --
[www.foxoman.net](https://www.foxoman.net)
