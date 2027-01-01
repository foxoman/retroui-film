#!/bin/sh
# The apps in the film, filmed again as they are now. Linux, with ffmpeg; each app is built whole, which takes minutes.
#
#   APPS=~/apps RETROUI=~/retroui sh takes/make.sh          all of them
#   APPS=~/apps RETROUI=~/retroui sh takes/make.sh stories  one: stories, notebook, playing
#
# APPS is the folder the apps are cloned in (cloned there when they are not). Each is built from its own code, unchanged,
# by a file of a few lines beside this one; `recording` in studio.nim does the rest.
set -e
cd "$(dirname "$0")"
here=$PWD; apps=${APPS:-$here/apps}; out=$here/build
kit=${RETROUI:+--path:$(cd "${RETROUI:-.}" && pwd)/src}
mkdir -p "$apps" "$out"
app() { [ -d "$apps/$1" ] || git clone -q --depth 1 "https://github.com/foxoman/$1" "$apps/$1"; }
build() { # NAME, and what its app is built with
  n=$1; shift
  nim c -d:release -d:useMalloc --mm:orc --threads:on --hints:off --warnings:off $kit --path:"$here/.." --nimcache:"$out/nc-$n" -o:"$out/$n" "$@" "$n.nim"
}
film() { # a home of its own: nothing of yours is read, nothing is left
  home=$(mktemp -d); env HOME="$home" XDG_CONFIG_HOME="$home/c" XDG_DATA_HOME="$home/d" "$@"
}
for take in ${*:-stories notebook playing}; do
  case $take in
  stories)
    app Jamra
    build stories -d:retroWithout=markdown,mermaid --path:"$apps/Jamra/src"
    film JAMRA_FIXTURES="$apps/Jamra/tests/fixtures" JAMRA_DATABASE="$out/jamra.db" RETRO_TEST=1 "$out/stories"
    rm -f "$out"/jamra.db* ;;
  notebook)
    app daftar
    build notebook -d:retroFonts:none --path:"$apps/daftar/src"
    # (once before: its first page shows you round, and is done with after that)
    printf '30 click My notebook\n90 click Draw\n115 click Draw\n140 click Draw\n165 click Draw\n190 click Draw\n215 click Draw\n' > "$out/tour.txt"
    film sh -c "STEPS='$out/tour.txt' FRAMES=280 '$out/notebook' && '$out/notebook'" ;;
  playing)
    app nowplaying
    build playing -d:retroFonts=none --path:"$apps/nowplaying"
    a=$here/art
    for style in 0 1; do
      film NOWPLAYING_DEMO=1 NOWPLAYING_ART="$a/harbour.png,$a/lanterns.png,$a/orbit.png" NOWPLAYING_APPICON="$a/player.png" \
        NOWPLAYING_LOOK=2 NOWPLAYING_MOTION=1 NOWPLAYING_SIZE=3 NOWPLAYING_STYLE=$style NOWPLAYING_TALL=$style "$out/playing"
    done ;;
  *) echo "no take is called $take: stories, notebook, playing"; exit 1 ;;
  esac
done
