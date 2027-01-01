# Make a film with an AI agent (MCP)

`filmmcp` is a small server that speaks the Model Context Protocol. Your agent -- Claude Code,
Claude Desktop, an editor's agent, any program that takes MCP servers -- uses it to read your app,
write the film, build it, **look at its frames**, mend what is wrong and make the MP4. You say what
the film is about, and approve what it does.

It is one Nim file and needs only Nim's own library. It works in one folder: your app's.

1. [Set it up](#1-set-it-up)
2. [Tell your agent](#2-tell-your-agent)
3. [Ask for the film](#3-ask-for-the-film)
4. [What it can do](#4-what-it-can-do)
5. [The app itself, running, for the agent to try](#5-the-app-itself-running-for-the-agent-to-try)
6. [What to know about safety](#6-what-to-know-about-safety)
7. [When it goes wrong](#7-when-it-goes-wrong)

## 1. Set it up

What a film by hand needs ([the list](guide.md#1-what-you-need)): Nim 2.4.4, a C compiler, ffmpeg,
`nimble install retroui`. Then:

```sh
git clone https://github.com/foxoman/retroui-film
cd retroui-film
nim c -d:release filmmcp.nim
```

That gives `filmmcp` (`filmmcp.exe` on Windows). `studio.nim` and the guide are inside it: it puts
`studio.nim` in your app's folder when it is not there.

An app is best [easy to film](guide.md#3-make-the-app-easy-to-film): its window's code in a proc,
its `app` line under `when isMainModule`. One that is not is filmed from outside, as it runs, with
`film_record`. The agent does not change your app's files through this server.

## 2. Tell your agent

The command is `filmmcp`, its one argument the folder your app is in. Write both paths in full.

**Claude Code**, in your app's folder:

```sh
claude mcp add film -- /home/you/retroui-film/filmmcp /home/you/myapp
claude mcp list          # film: connected
```

For everyone who works on the project, a file `.mcp.json` in its folder instead:

```json
{
  "mcpServers": {
    "film": { "command": "/home/you/retroui-film/filmmcp", "args": ["/home/you/myapp"] }
  }
}
```

**Claude Desktop**: *Settings > Developer > Edit Config* opens `claude_desktop_config.json`. Put the
same `mcpServers` in it, then quit Claude and start it again. A program started from the desktop
often does not have your shell's PATH, so say where `nim` and `ffmpeg` are:

```json
{
  "mcpServers": {
    "film": {
      "command": "/Users/you/retroui-film/filmmcp",
      "args": ["/Users/you/myapp"],
      "env": { "PATH": "/Users/you/.nimble/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin" }
    }
  }
}
```

On Windows a path in JSON has two backslashes: `"C:\\Users\\you\\retroui-film\\filmmcp.exe"`. `PATH` there
is separated by `;` and must keep `C:\\Windows\\System32`.

**Any other agent** has a place for the same two things, a command and its arguments. The server
talks on its standard input and output ("stdio"); there is no address and no key.

To film with a copy of the kit instead of nimble's, add to `env`: `"RETROUI": "/home/you/retroui"`.

**On an Android phone**: the server itself builds in Termux. Claude Code has no Android build; run
it, with Nim, ffmpeg and the kit, inside `proot-distro login ubuntu`, as on any Linux.

## 3. Ask for the film

Say what the app is, who the film is for, how long, and what must be seen. For example:

> Make a film of the app in this folder with the film tools. Read the guide first, then tally.nim.
> It is for people who travel with children. 20 seconds, wide and tall. Scenes: the name; adding
> "Sunglasses" to the list and ticking two things off; the same app on a phone, dark; the name with
> example.com/tally. Glass look, dark blue behind, yellow for the big words. Four words at most on
> the screen. Look at three frames of each scene, wide and tall, and mend what is cut off, too small
> or covered before you make the films. Say nothing about the app that you did not see in its code.

What then happens, and how long the first time:

| Step | Tool | |
|---|---|---|
| reads how a film is made, and your app | `film_guide`, `film_read` | at once |
| writes `tallyfilm.nim` | `film_write` | you see the code before it is written |
| builds it, mends what the compiler says | `film_build`, `film_wait` | 2 to 5 minutes the first time, then less |
| looks at all scenes at a glance, then at single frames; changes the film, looks again | `film_still` | seconds each |
| asks what a viewer would trip over | `film_check` | about as long as the film lasts |
| makes the films | `film_make`, `film_wait` | about a minute each |

The films are in your app's folder, in `out/`: `tallyfilm.mp4` and `tallyfilm-tall.mp4`. The film's
code is an ordinary file beside your app: go on by hand from there ([the guide](guide.md)), or ask
for a change: *"the second scene two beats longer, and 'Tick it.' in yellow"*.

**Look at the film yourself before you show it.** The agent sees single pictures. It does not
hear the music and does not see the movement.

**A skill for the agent.** [`skills/retroui-film`](../skills/retroui-film/SKILL.md) has what makes a film good, in
a page: the story, the shots, what to look at. For Claude Code, copy the folder to `.claude/skills/` in your app's
folder or your home, or `npx skills add foxoman/retroui-film`. Claude's apps take the folder as a zip, under Skills.

## 4. What it can do

| Tool | Its arguments | Gives |
|---|---|---|
| `film_guide` | | [the guide](guide.md), and a whole film with its app |
| `film_read` | `file` (none: the list) | a Nim or Markdown file of the folder |
| `film_write` | `film`, `code` | writes `FILM.nim`, all of it |
| `film_build` | `film` | the compiler's errors, or the scenes and the frame each starts at |
| `film_still` | `film`, `frames` (1 to 8; none: all scenes at a glance), `tall` | those frames as pictures |
| `film_check` | `film`, `tall` | words off the page, too small, gone too soon; a scene with no sound |
| `film_record` | `film` | films a whole app as it runs, unchanged, in an empty home of its own: a recording for `footage` |
| `film_make` | `film`, `tall`, `scene` | makes the MP4, or one scene of it, and says where it is |
| `film_wait` | `stop` | the result of what is still being made; `stop: true` ends it |

A call is answered within 45 seconds, since many agents give up on one after 60: what takes longer
goes on, and the agent asks `film_wait`.

To see that it works without an agent, talk to it yourself:

```sh
echo '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"film_read","arguments":{}}}' | ./filmmcp ~/myapp
```

## 5. The app itself, running, for the agent to try

`filmmcp` films the app; it is not for trying it out. The kit has a second server, for an app that is
running: the agent sees its controls by name, clicks and types in it, and takes pictures of its
window. Use both when the agent should find out for itself what is worth showing, or which names to
give the hand. Any app made with the kit has it built in:

```sh
nim c -d:release -d:useMalloc tally.nim
RETRO_DRIVE=7000 ./tally &                      # the app, on port 7000 of this computer alone
claude mcp add app -- retrokit mcp 7000         # retrokit comes with `nimble install retroui`
```

| Tool | |
|---|---|
| `ui_controls` | the controls, with their role, name and value: the names `click(40, "...")` takes |
| `ui_screenshot` | a picture of the window |
| `ui_click`, `ui_drag`, `ui_type`, `ui_key`, `ui_set` | uses the app |
| `ui_wait` | until a control is there, or gone |

Then: *"Try the app with the app tools, find the one thing worth showing, and film it with the film
tools."* Start the app before the agent: its server ends when there is no app on the port. More in the
kit's [manual](https://github.com/foxoman/retroui/blob/main/BUILDING.md).

## 6. What to know about safety

- **A film is a program.** `film_build`, `film_still`, `film_check`, `film_make` and `film_record` compile and run what the agent wrote, with
  your rights on your computer. Agents ask before each tool: read the code `film_write` shows you, and
  do not let an agent you do not trust run without asking.
- It reads only `.nim`, `.nims`, `.nimble` and `.md` files, and only in the folder you gave it. It
  writes only films -- a new file, or one it wrote itself -- `studio.nim` when there is none, and
  `out/`. A file of yours is never written over.
- A recorded app runs with an empty home folder, `out/home`: your own notes, accounts and settings are not in the
  picture. It is the app itself all the same, and does what the steps do in it.
- It uses no network. What it reads goes to your agent, and with it to the service the agent uses.

## 7. When it goes wrong

| | |
|---|---|
| the agent has no film tools | the path of `filmmcp` is not a full one, or the agent was not started again. `claude mcp list` says what is connected |
| `The Nim compiler is not in the PATH` | add `PATH` to the server's `env` ([above](#2-tell-your-agent)) |
| `ffmpeg is not installed` | the same, for ffmpeg |
| `cannot open file: retroui` | `nimble install retroui`, or `RETROUI` in `env` |
| `Still building ...` again and again | the first build on a slow computer. Longer than 10 minutes: `film_wait` with `stop: true` |
| `... is a file of the person's` | the film needs a name no file of yours has |
| the app's own window comes up while it builds pictures | its `app` line is not under `when isMainModule` |
| the film is dull, or says too much | say so, as to a person: which scene, what instead. Name a film you like |
