## Tally -- a very small app, here to be filmed by starter.nim.
##
## What makes an app easy to film: the code of its frame is in a proc of its own, and its data in
## variables the film can fill.
##
##   nim c -r tally.nim
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net -- sultan@foxoman.net

import retroui

type Item* = tuple[name: string; done: bool]

var
  things*: seq[Item] = @[("Passport", true), ("Charger", false)]
  typed*: string

proc tallyFrame*() =
  ## The whole window, once a frame.
  var n = 0
  for i in things: n += ord(i.done)
  heading "Packing"
  progress(if things.len > 0: n / things.len else: 0.0, showText = false)
  row([-1, 0]):
    edit(typed, hint = "Something to bring")
    if button("&Add", isDefault = true) and typed.len > 0:
      things.add (typed, false)
      typed = ""
  for i in 0 ..< things.len:
    withId(i): checkbox(things[i].name, things[i].done)

when isMainModule:
  app "Tally", 360, 420: tallyFrame()
