#!/bin/bash
# Puts a song on the film: film/add-music.sh <audio file> [start-seconds]
# The picture is copied untouched, so this can be run again with another song or start point.
set -euo pipefail
[ $# -ge 1 ] || { echo "Usage: film/add-music.sh <audio file> [start-seconds]"; exit 1; }
song=$1 start=${2:-0}
film="$(cd "$(dirname "$0")/.." && pwd)/site/film.mp4"
[ -f "$song" ] || { echo "No such file: $song"; exit 1; }
[ -f "$film" ] || { echo "Render the film first: node film/render.mjs"; exit 1; }

long=$(ffprobe -v error -select_streams v:0 -show_entries stream=duration -of csv=p=0 "$film" | tr -d ,)
fade="aresample=48000,apad,atrim=0:$long,afade=t=in:d=0.4,afade=t=out:st=$(echo "$long - 2.5" | bc):d=2.5"
level="loudnorm=I=-16:TP=-1.5:LRA=11"

# Measure first, then set the level exactly.
seen=$(ffmpeg -hide_banner -nostats -ss "$start" -t "$long" -i "$song" -map 0:a:0 -af "$fade,$level:print_format=json" -f null - 2>&1)
get() { echo "$seen" | sed -n "s/.*\"$1\" : \"\(.*\)\".*/\1/p"; }
case "$(get input_i)" in ""|-inf) echo "There is no sound at ${start}s in that file."; exit 1;; esac
exact="$level:measured_I=$(get input_i):measured_TP=$(get input_tp):measured_LRA=$(get input_lra):measured_thresh=$(get input_thresh):offset=$(get target_offset):linear=true"

new="${film%.mp4}.new.mp4"; trap 'rm -f "$new"' EXIT
ffmpeg -v error -y -i "$film" -ss "$start" -t "$long" -i "$song" -filter_complex "[1:a:0]$fade,$exact,aresample=48000[a]" \
  -map 0:v:0 -map "[a]" -map_metadata -1 -c:v copy -c:a aac -b:a 160k -ac 2 -t "$long" -movflags +faststart "$new"
mv "$new" "$film"
echo "Done: $film (${long}s, $(($(stat -f %z "$film") / 1000)) KB)"
