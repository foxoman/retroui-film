## Films made by an AI agent: this is an MCP server. The agent (Claude Code, Claude Desktop, an
## editor's agent, any program that speaks the Model Context Protocol) reads the guide and your
## app, writes a film, builds it, looks at its frames and makes the MP4 -- in one folder.
##
##   nim c -d:release filmmcp.nim
##   claude mcp add film -- ~/retroui-film/filmmcp ~/myapp      # the folder your app is in
##
## It writes only films: a new file, or one it wrote itself (they begin with `Mark`), and `out/`
## for what is built. A film is a program, though, and to look at it is to run it: the agent's
## program asks you before each step, and there you see the code. docs/mcp.md says it all.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net -- sultan@foxoman.net

import std/[base64, json, os, osproc, streams, strtabs, strutils, times]
when not defined(windows): import std/posix

const
  McpVersion = "2025-06-18"
  Mark = "## A film written over MCP (filmmcp.nim)."
  Patience = 45                    # seconds a call waits: many agents give up on one after 60
  Guide = staticRead("docs/guide.md") & "\n\n# starter.nim, a whole film\n\n```nim\n" & staticRead("starter.nim") &
          "```\n\n# tally.nim, the app it films\n\n```nim\n" & staticRead("tally.nim") & "```\n"
  Studio = staticRead("studio.nim")

type Refused = object of CatchableError

var folder: string                 # the one folder it works in

# ---- answers --------------------------------------------------------------------------------------

proc say(t: string; isError = false): JsonNode =
  %*{"content": [{"type": "text", "text": t}], "isError": isError}

proc refuse(why: string) = raise newException(Refused, why)

# ---- what takes long: one at a time, looked at from call to call ----------------------------------

var
  doing: Process                   # nil: nothing
  what = ""                        # what it is doing
  said = ""                        # what it wrote so far
  whenDone: proc (said: string; code: int): JsonNode
  answerBy = 0.0                   # when this call has to be answered

proc wrote(p: Process): bool =
  ## It wrote something, or closed its output. (osproc's `hasData` waits for it, but on Windows.)
  when defined(windows): p.hasData
  else:
    var fd = TPollfd(fd: cint(p.outputHandle), events: POLLIN)
    poll(addr fd, 1, 0) > 0

proc wait(): JsonNode =
  if doing == nil: return say("Nothing is being made.")
  while epochTime() < answerBy:
    var line = ""
    if doing.wrote and doing.outputStream.readLine(line): said.add line & "\n"
    elif doing.running: sleep 50
    else:
      while doing.outputStream.readLine(line): said.add line & "\n"
      let code = doing.waitForExit()
      doing.close()
      doing = nil
      return whenDone(said.strip, code)
  say("Still " & what & ". Call film_wait to go on waiting.")

proc stop() =
  if doing != nil:
    doing.kill()
    discard doing.waitForExit()
    doing.close()
    doing = nil

proc start(name, exe: string; args: seq[string]; dir: string; done: proc (said: string; code: int): JsonNode; env: StringTableRef = nil): JsonNode =
  if doing != nil: refuse("Still " & what & ". Call film_wait first.")
  doing = startProcess(exe, dir, args, env, options = {poUsePath, poStdErrToStdOut})
  doing.inputStream.close()
  what = name
  said = ""
  whenDone = done
  wait()

# ---- files, in the folder only --------------------------------------------------------------------

proc filmName(a: JsonNode): string =
  ## `tallyfilm` of "tallyfilm" or "tallyfilm.nim": a name, never a path.
  result = a{"film"}.getStr
  result.removeSuffix(".nim")
  if not result.validIdentifier: refuse("A film's name is letters and digits, like tallyfilm: not \"" & result & "\".")

proc program(name: string): string = folder / "out" / addFileExt(name, ExeExt)

proc built(a: JsonNode): string =
  ## The film's program, when it is there and as new as its code.
  let name = filmName(a)
  if not fileExists(folder / name & ".nim"): refuse("There is no " & name & ".nim. Write it with film_write.")
  result = program(name)
  if not fileExists(result) or getLastModificationTime(result) < getLastModificationTime(folder / name & ".nim"):
    refuse(name & " is not built since it was written. Call film_build.")

proc read(a: JsonNode): JsonNode =
  let file = a{"file"}.getStr
  if file.len == 0:
    var there: seq[string]
    for f in walkDirRec(folder, relative = true):
      if f.splitFile.ext == ".nim" and not f.startsWith("out" & DirSep) and "nimcache" notin f and there.len < 200: there.add f
    return say(if there.len > 0: there.join("\n") else: "There is no Nim file in " & folder & ".")
  let path = try: expandFilename(folder / file) except OSError: ""
  if path.len == 0: refuse("There is no " & file & ".")
  if not path.startsWith(folder & DirSep) or path.splitFile.ext notin [".nim", ".md", ".nims", ".nimble"]:
    refuse("Only Nim and Markdown files in " & folder & " are read.")
  if getFileSize(path) > 300_000: refuse(file & " is over 300 KB.")
  say(readFile(path))

proc write(a: JsonNode): JsonNode =
  let name = filmName(a)
  let path = folder / name & ".nim"
  if fileExists(path) and not readFile(path).startsWith(Mark):
    refuse(name & ".nim is a file of the person's, not a film written here. Take another name.")
  let code = a{"code"}.getStr
  if code.strip.len == 0: refuse("There is no code.")
  writeFile(path, if code.startsWith(Mark): code else: Mark & "\n\n" & code)
  say("Written: " & path & ". Next: film_build.")

# ---- the film -------------------------------------------------------------------------------------

proc build(a: JsonNode): JsonNode =
  let name = filmName(a)
  if not fileExists(folder / name & ".nim"): refuse("There is no " & name & ".nim. Write it with film_write.")
  if findExe("nim").len == 0: refuse("The Nim compiler is not in the PATH this server was started with (docs/mcp.md).")
  if not fileExists(folder / "studio.nim"): writeFile(folder / "studio.nim", Studio)
  createDir(folder / "out")
  var args = @["c", "-d:release", "-d:useMalloc", "-d:retroNoSystemFont", "--hints:off", "--warnings:off", "--colors:off"]
  if getEnv("RETROUI").len > 0: args.add "--path:" & getEnv("RETROUI") / "src"
  let records = "studio.recording" in readFile(folder / name & ".nim")
  start("building " & name, "nim", args & @["-o:" & program(name), name & ".nim"], folder, proc (said: string; code: int): JsonNode =
    if code != 0:
      let lines = said.splitLines
      return say("It does not build:\n" & lines[0 ..< min(40, lines.len)].join("\n"), true)
    if records: return say("Built. film_record runs it.")
    start("reading its scenes", program(name), @["plan"], folder / "out", proc (said: string; code: int): JsonNode =
      say((if code == 0: "Built. Its scenes, by the frame each starts at:\n" else: "Built, but it stops:\n") & said, code != 0)))

proc still(a: JsonNode): JsonNode =
  let exe = built(a)
  # (no frames named: three of each scene, side by side)
  var args = @["still"]
  for n in a{"frames"}.getElems: args.add $n.getInt
  let all = args.len == 1
  if all: args = @["contact", filmName(a) & "-contact.png"]
  if args.len > 9: refuse("Name one to eight frames, or none.")
  if a{"tall"}.getBool: args.add "--tall"
  let dir = folder / "out"
  start("drawing the frames", exe, args, dir, proc (said: string; code: int): JsonNode =
    if code != 0: return say(said, true)
    result = say(said)
    for f in said.splitLines:
      # (as large as is looked at, not as is filmed)
      let small = dir / f.changeFileExt("jpg")
      let (why, code) = execCmdEx("ffmpeg -y -loglevel error -i " & quoteShell(dir / f) &
        " -vf scale=" & (if all: "1500:2400" else: "1000:1000") & ":force_original_aspect_ratio=decrease:force_divisible_by=2 -q:v 4 " & quoteShell(small))
      if code != 0: return say("ffmpeg: " & why, true)
      result["content"].add %*{"type": "image", "data": encode(readFile(small)), "mimeType": "image/jpeg"})

proc check(a: JsonNode): JsonNode =
  let exe = built(a)
  start("checking the film", exe, @["check"] & (if a{"tall"}.getBool: @["--tall"] else: @[]), folder / "out",
    proc (said: string; code: int): JsonNode = say(said, code != 0))

proc record(a: JsonNode): JsonNode =
  ## A program that films a whole app as it runs: with a home of its own, so nothing of the person's is in the picture.
  let exe = built(a)
  if "studio.recording" notin readFile(folder / filmName(a) & ".nim"): refuse("It films no running app: film_make makes a film.")
  let home = folder / "out" / "home"
  removeDir(home)
  createDir(home)
  let env = newStringTable(modeStyleInsensitive)
  for k, v in envPairs(): env[k] = v
  for k in ["HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME", "APPDATA", "LOCALAPPDATA"]: env[k] = home
  start("filming the app", exe, @[], folder / "out", (proc (said: string; code: int): JsonNode =
    say(said & (if code == 0: "\nIt is in " & folder / "out" & ". In a film: footage(beside\"out/NAME.mp4\", f)." else: ""), code != 0)), env)

proc make(a: JsonNode): JsonNode =
  let exe = built(a)
  let part = a{"scene"}.getStr
  if part.len > 0 and not part.validIdentifier: refuse("\"" & part & "\" is not a scene's name.")
  let file = folder / "out" / filmName(a) & (if part.len > 0: "-" & part else: "") &
             (if a{"tall"}.getBool: "-tall" else: "") & ".mp4"
  var args = @["make", file]
  if part.len > 0: args.add part
  if a{"tall"}.getBool: args.add "--tall"
  start("making the film", exe, args, folder / "out", proc (said: string; code: int): JsonNode = say(said, code != 0))

# ---- MCP ------------------------------------------------------------------------------------------

proc schema(props: JsonNode; required: openArray[string] = []): JsonNode =
  %*{"type": "object", "properties": props, "required": %required}

let
  film = %*{"type": "string", "description": "the film's name, as its file is called without .nim: tallyfilm"}
  tall = %*{"type": "boolean", "description": "true: 1080 x 1920, for phones; else 1920 x 1080"}

let tools = %*[
  {"name": "film_guide", "description": "How a film is made with studio.nim: every call, the rules that make it look " &
     "right, and a whole film with the app it films. Read it before you write one.", "inputSchema": schema(%*{})},
  {"name": "film_read", "description": "Reads a Nim or Markdown file of the app's folder: read the app before you film it, " &
     "for its frame's proc, its variables and the labels of its controls. With no file: lists the Nim files.",
   "inputSchema": schema(%*{"file": {"type": "string", "description": "its path in the folder: tally.nim, src/app.nim"}})},
  {"name": "film_write", "description": "Writes the film's code, all of it: NAME.nim, which imports retroui, studio and the " &
     "app and ends in runFilm. Never the person's own files.",
   "inputSchema": schema(%*{"film": film, "code": {"type": "string", "description": "the whole file"}}, ["film", "code"])},
  {"name": "film_build", "description": "Builds the film: the compiler's errors, or its scenes and the frame each starts at. " &
     "Takes minutes the first time: film_wait until it is done.", "inputSchema": schema(%*{"film": film}, ["film"])},
  {"name": "film_still", "description": "Pictures of some of the film's frames, 30 to a second; with no frames named, one " &
     "picture with three of each scene. Look at each scene, in the middle of its movement and at rest, wide and tall, before film_make.",
   "inputSchema": schema(%*{"film": film, "tall": tall, "frames": {"type": "array", "items": {"type": "integer"},
     "description": "one to eight frame numbers, counted from the film's start; none: all scenes at a glance"}}, ["film"])},
  {"name": "film_check", "description": "Draws the whole film and says what a viewer would trip over: words off the page, too " &
     "small, gone before they are read, a scene with no sound. Takes about as long as the film lasts.",
   "inputSchema": schema(%*{"film": film, "tall": tall}, ["film"])},
  {"name": "film_record", "description": "Films a whole app as it runs, with its own `app` line and unchanged, by a program " &
     "written with film_write that calls studio.recording and includes the app (the guide, step 6), and built with film_build.",
   "inputSchema": schema(%*{"film": film}, ["film"])},
  {"name": "film_make", "description": "Makes the MP4 with its sound, or one scene of it, and says where it is.",
   "inputSchema": schema(%*{"film": film, "tall": tall, "scene": {"type": "string", "description": "one scene alone"}}, ["film"])},
  {"name": "film_wait", "description": "Waits for the build, the pictures or the film that is being made, up to 45 seconds, " &
     "and gives its result.", "inputSchema": schema(%*{"stop": {"type": "boolean", "description":
     "true: stop it instead, when it never ends"}})}]

proc call(name: string; a: JsonNode): JsonNode =
  answerBy = epochTime() + Patience
  try:
    case name
    of "film_guide": say(Guide)
    of "film_read": read(a)
    of "film_write": write(a)
    of "film_build": build(a)
    of "film_still": still(a)
    of "film_check": check(a)
    of "film_record": record(a)
    of "film_make": make(a)
    of "film_wait":
      if a{"stop"}.getBool:
        stop()
        say("Stopped.")
      else: wait()
    else: say("There is no tool " & name & ".", true)
  except CatchableError as e: say(e.msg, true)

proc answer(msg: JsonNode): JsonNode =
  ## nil: it wants none.
  if msg.kind != JObject or not msg.hasKey("id"): return nil
  result = %*{"jsonrpc": "2.0", "id": msg["id"]}
  case msg{"method"}.getStr
  of "initialize":
    result["result"] = %*{"protocolVersion": McpVersion, "capabilities": {"tools": {}},
      "serverInfo": {"name": "retroui-film", "version": "1.2"},
      "instructions": "Makes a film of the Retro Nim UI app in " & folder & ". Start with film_guide, then film_read the app."}
  of "ping": result["result"] = newJObject()
  of "tools/list": result["result"] = %*{"tools": tools}
  of "tools/call": result["result"] = call(msg{"params", "name"}.getStr, msg{"params", "arguments"})
  else: result["error"] = %*{"code": -32601, "message": "no method " & msg{"method"}.getStr}

when isMainModule:
  folder = try: expandFilename(if paramCount() > 0: paramStr(1) else: getAppDir())
           except OSError: quit("filmmcp: there is no folder " & paramStr(1))
  var line = ""
  while stdin.readLine(line):
    if line.strip.len == 0: continue
    let r = try: answer(parseJson(line))
            except JsonParsingError: %*{"jsonrpc": "2.0", "id": nil, "error": {"code": -32700, "message": "not JSON"}}
    if r != nil:
      stdout.writeLine $r
      stdout.flushFile
  stop()
