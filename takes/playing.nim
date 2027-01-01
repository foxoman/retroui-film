## Now Playing, filmed on its own made-up player: github.com/foxoman/nowplaying (make.sh says how).
from studio import nil
from std/os import getEnv
if getEnv("NOWPLAYING_STYLE") == "1":
  studio.recording("playing-card.mp4", 1240, 1640, 150, [studio.click(75, "Step forward")], dense = 2, touch = true)
else:
  studio.recording("playing-record.mp4", 1720, 560, 150, [studio.click(75, "Step forward")], dense = 2, touch = true)
include nowplaying
