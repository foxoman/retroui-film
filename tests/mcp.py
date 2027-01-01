#!/usr/bin/env python3
"""Plays the agent: makes the starter's film through filmmcp, in a folder of its own.

    nim c -d:release -o:out/filmmcp filmmcp.nim
    RETROUI=../retroui python3 tests/mcp.py      # RETROUI: the kit from a folder, else nimble's
"""
import base64, json, os, pathlib, shutil, subprocess, tempfile, time

here = pathlib.Path(__file__).resolve().parent.parent
if os.environ.get("RETROUI"):
    os.environ["RETROUI"] = str(pathlib.Path(os.environ["RETROUI"]).resolve())
app = pathlib.Path(tempfile.mkdtemp()).resolve() / "app"
app.mkdir()
shutil.copy(here / "tally.nim", app)
server = subprocess.Popen([here / "out/filmmcp", app], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
count = 0


def ask(method, **params):
    global count
    count += 1
    server.stdin.write(json.dumps({"jsonrpc": "2.0", "id": count, "method": method, "params": params}) + "\n")
    server.stdin.flush()
    asked = time.time()
    answer = json.loads(server.stdout.readline())
    assert answer["id"] == count and time.time() - asked < 55    # (agents give up after 60)
    return answer


def tool(name, **arguments):
    result = ask("tools/call", name=name, arguments=arguments)["result"]
    while result["content"][0]["text"].startswith("Still "):
        result = ask("tools/call", name="film_wait", arguments={})["result"]
    return result


def fails(why, name, **arguments):
    result = tool(name, **arguments)
    assert result["isError"] and why in result["content"][0]["text"], (name, arguments, result)


assert ask("initialize", protocolVersion="2025-06-18", capabilities={})["result"]["serverInfo"]["name"] == "retroui-film"
assert len(ask("tools/list")["result"]["tools"]) == 9
assert ask("no/such")["error"]["code"] == -32601
assert "runFilm" in tool("film_guide")["content"][0]["text"]
assert tool("film_read")["content"][0]["text"] == "tally.nim"
assert "tallyFrame" in tool("film_read", file="tally.nim")["content"][0]["text"]

# what it must not do
(app.parent / "secret.nim").write_text("no")
os.symlink(app.parent / "secret.nim", app / "link.nim")
(app / "key.txt").write_text("no")
for path in ["../secret.nim", "link.nim", "key.txt"]:
    fails("Only Nim and Markdown files", "film_read", file=path)
fails("is a file of the person's", "film_write", film="tally", code="x")
fails("not", "film_write", film="../evil", code="x")
fails("There is no", "film_still", film="none", frames=[1])

# a mistake in the code comes back as the compiler says it
tool("film_write", film="tallyfilm", code="import retroui, studio\nnonsense")
fails("nonsense", "film_build", film="tallyfilm")

# a program that never ends is waited for, and stopped
tool("film_write", film="loops", code="import std/os\nwhile true: sleep 1000")
result = ask("tools/call", name="film_build", arguments={"film": "loops"})["result"]
assert result["content"][0]["text"].startswith("Still "), result
assert tool("film_wait", stop=True)["content"][0]["text"] == "Stopped."
assert tool("film_wait")["content"][0]["text"] == "Nothing is being made."

# the film
tool("film_write", film="tallyfilm", code=(here / "starter.nim").read_text())
built = tool("film_build", film="tallyfilm")
assert not built["isError"] and "510  phone" in built["content"][0]["text"], built
for tall in [False, True]:
    seen = tool("film_still", film="tallyfilm", frames=[60, 250], tall=tall)["content"]
    assert [c["type"] for c in seen] == ["text", "image", "image"], seen[0]
    (app / f"out/seen-{tall}.jpg").write_bytes(base64.b64decode(seen[2]["data"]))
whole = tool("film_still", film="tallyfilm")["content"]
assert [c["type"] for c in whole] == ["text", "image"], whole[0]
(app / "out/contact.jpg").write_bytes(base64.b64decode(whole[1]["data"]))
for tall in [False, True]:
    looked = tool("film_check", film="tallyfilm", tall=tall)["content"][0]["text"]
    assert looked == "nothing to mend", looked
made = tool("film_make", film="tallyfilm", scene="title")
assert not made["isError"] and (app / "out/tallyfilm-title.mp4").stat().st_size > 20000, made

# a whole app, filmed as it runs, its `app` line and all
fails("films no running app", "film_record", film="tallyfilm")
tool("film_write", film="tallytake", code="""from studio import nil
studio.recording("tally.mp4", 720, 840, 60, [studio.click(20, "Charger")], scale = 200, warm = 0.5)
include tally
""")
assert "film_record" in tool("film_build", film="tallytake")["content"][0]["text"]
took = tool("film_record", film="tallytake")
assert not took["isError"] and "60 frames, 720 x 840" in took["content"][0]["text"], took
server.stdin.close()
assert server.wait(10) == 0
print("filmmcp: as it should be --", app)
