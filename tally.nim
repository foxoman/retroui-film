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
  items*: seq[Item] = @[("Passport", true), ("Charger", false)]
  item*: string

proc tallyFrame*() =
  ## The whole window, once a frame.
  var n = 0
  for i in items: n += ord(i.done)
  heading "Packing"
  progress(if items.len > 0: n / items.len else: 0.0, showText = false)
  row([-1, 0]):
    edit(item, hint = "Something to bring")
    if button("&Add", isDefault = true) and item.len > 0:
      items.add (item, false)
      item = ""
  for i in 0 ..< items.len:
    withId(i): checkbox(items[i].name, items[i].done)

when isMainModule:
  app "Tally", 360, 420: tallyFrame()
