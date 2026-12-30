#!/bin/sh
# Both films as GitHub makes them, checked:
#   out/retroui-film.mp4         1920 x 1080
#   out/retroui-film-tall.mp4    1080 x 1920, for phones
#   out/retroui-film-small.mp4   1280 x 720, under the 10 MB a video in a README may have
#   out/starter.mp4              the starter's, so that it always works
#
#   sh make.sh                       with Nim 2.4.4, ffmpeg and `nimble install retroui`
#   RETROUI=../retroui sh make.sh    with the kit from a folder
#   sh make.sh gif                   docs/film.gif and docs/film-tall.gif, from the films in out/
set -eu
cd "$(dirname "$0")"

if [ "${1:-}" = gif ]; then
  # (a glimpse of each scene, ten frames a second)
  parts=""
  for p in 120-170 268-318 385-425 470-500 655-695 726-800 855-888 1028-1064 1095-1150 1290-1370 1555-1600 1885-1950; do
    parts="$parts+between(n,${p%-*},${p#*-})"
  done
  for f in "film 560" "film-tall 250"; do
    set -- $f
    ffmpeg -y -loglevel error -i "out/retroui-$1.mp4" -vf "select='(${parts#+})*not(mod(n,3))',setpts=N/10/TB,scale=$2:-2:flags=lanczos,split[a][b];[a]palettegen=max_colors=128:stats_mode=diff[p];[b][p]paletteuse=dither=none:diff_mode=rectangle" \
      -r 10 "docs/$1.gif"
  done
  ls -l docs/*.gif
  exit
fi

build() {
  nim c -d:release -d:useMalloc -d:retroNoSystemFont --hints:off --warnings:off ${RETROUI:+--path:"$RETROUI/src"} \
    -o:"out/$1" "$1.nim"
}

check() {   # FILE WIDTH HEIGHT FRAMES: the picture's size, every frame there, and a sound
  got=$(ffprobe -v error -show_entries stream=codec_type,width,height,nb_frames -of csv=p=0 "$1" | tr '\n' ' ')
  case "$got" in
    "video,$2,$3,$4 audio,"*) echo "$1: as it should be" ;;
    *) echo "$1 is not $2 x $3 with $4 frames and a sound: $got" >&2; exit 1 ;;
  esac
}

mkdir -p out
build film
build starter
out/film make out/retroui-film.mp4
out/film make out/retroui-film-tall.mp4 --tall
out/starter make out/starter.mp4
ffmpeg -y -loglevel error -i out/retroui-film.mp4 -vf scale=1280:-2 -c:v libx264 -preset slow -crf 21 -maxrate 950k \
  -bufsize 1900k -pix_fmt yuv420p -c:a aac -b:a 112k -movflags +faststart out/retroui-film-small.mp4

check out/retroui-film.mp4 1920 1080 2040
check out/retroui-film-tall.mp4 1080 1920 2040
check out/starter.mp4 1920 1080 630
[ "$(wc -c < out/retroui-film-small.mp4)" -lt 10000000 ] || { echo "the small film is over 10 MB" >&2; exit 1; }
ls -l out/*.mp4
