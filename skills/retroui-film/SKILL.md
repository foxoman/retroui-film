---
name: retroui-film
description: Makes a film of an app built with Retro Nim UI (the retroui Nim package) -- a promo, a product video, a demo, a Short -- with the studio at github.com/foxoman/retroui-film, by hand or through its MCP server (film_* tools). Use when someone asks to film, show, demo or promote a retroui app, to change such a film, or to check one. Not for web pages or apps made with something else.
---

# A film of a retroui app

The film is a Nim program: it draws every frame in memory with the kit, uses the app with a hand of its own, makes
the music and packs an MP4. Nothing is recorded from a screen.

## First

1. Is the studio there? The `film_*` tools (the MCP server `filmmcp`), or `studio.nim` beside the app. Else:
   `git clone https://github.com/foxoman/retroui-film`, and copy `studio.nim` to the app's folder. It needs Nim 2.4.4,
   ffmpeg, `nimble install retroui`; on Linux and Termux libX11 too. Name what is missing; install nothing unasked.
2. Read the guide: `film_guide`, or `docs/guide.md`. Every call is in it. Never guess one.
3. Read the app: its window's proc, the variables it shows, the labels of its controls.
4. Settle with the person, in three lines: who it is for, the one thing it shows, where people get the app. Ask
   what names and data may be on the screen. Their own notes, accounts and guests never are.

## Which way to film the app

| The app | Film it with |
|---|---|
| its window's code is in a proc, `app` under `when isMainModule` | `filmWindow` or `pass`, in the film |
| larger: pages, files, its own `app` line | `studio.recording` and `include`, then `footage` (`film_record`). Its files are not changed |
| needs a phone or the network | the person's own screen recording, by `footage`; pictures, by `picture` |

## The story

- 15 to 30 seconds for an app. A name, one thing done from the first press to the result, one thing people do not
  expect, the name again with where to get it.
- Four words or fewer at a time. A caption for what matters: most people watch with the sound off.
- Only what is true of the app as it is. Measure a number before it is on the screen.

## The shots

- Each is held 2 to 6 seconds, then cut. A cut comes up out of the ground: `veil`.
- Close shots share a tilt (44 degrees back, about 20 to one side). One point is sharp, what is being used.
- The camera drifts: zoom 1.25 times at most in a shot. It does not pan to the next thing.
- The last shot of an app is flat and whole.
- Draw what is filmed large: a small picture seen from close by is a blur.
- Tall is laid out again with `shape(wide, high)`: words on top, the app under them, nothing in the last fifth.

## The sound

`cues` with the same steps the hand does, `cue(..., cDone)` when it worked, nothing on a cut. Music under it, soft where
there is something to read.

## Look, then make

1. Build. All scenes at a glance: `film_still` with no frames, or `./film contact`.
2. Each scene at three frames, wide and tall: is a word cut off, a control covered, the sharp thing the right one?
3. `film_check`, or `./film check`, wide and `--tall`. Mend what it says, or say why it stays.
4. Make both films. Tell the person where they are, and what you could not judge: you saw still pictures, and did not
   hear it.

## When it goes wrong

- `no control is called "..."`: take a name from the list it gives. Early in a recording the page may not be there yet.
- Two clicks are 22 frames apart or more, the first at frame 20 or later, typing 12 after the click before it.
- A scene drawn alone has not seen those before it: set its data at `f == 0`.
- More: the end of the guide.
