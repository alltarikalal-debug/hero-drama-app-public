#!/usr/bin/env bash
# Build a real three-rung HLS ladder with ffmpeg for the player proof.
#
# Usage: make_hls_ladder.sh <ladder-out-dir> <media-out-dir>
#
# Produces:
#   <ladder>/master.m3u8, <ladder>/v0|v1|v2/{index.m3u8,segN.ts}  360p, 480p, 720p
#   <media>/source.mp4    the progressive fallback the app plays when hls is absent
#   <media>/dub_en.mp4    the same picture with a burnt-in "DUB EN" mark, so a
#                         frame proves which file the player opened
#   <media>/poster.png    cover art for the fixture series
set -euo pipefail
LADDER=${1:?ladder out dir}
MEDIA=${2:?media out dir}
mkdir -p "$LADDER" "$MEDIA"

# 40 s of moving picture with a timecode burn-in, so any frame says where in the
# stream it is. 25 fps keeps the emulator's software decoder honest.
ffmpeg -v error -y \
  -f lavfi -i "testsrc2=size=1280x720:rate=25:duration=150" \
  -f lavfi -i "sine=frequency=440:duration=150" \
  -vf "drawtext=text='%{pts\\:hms}':fontcolor=white:fontsize=48:box=1:boxcolor=black@0.6:x=20:y=20" \
  -c:v libx264 -preset veryfast -pix_fmt yuv420p -c:a aac -shortest \
  "$MEDIA/source.mp4"

ffmpeg -v error -y -i "$MEDIA/source.mp4" \
  -vf "drawtext=text='DUB EN':fontcolor=yellow:fontsize=72:box=1:boxcolor=black@0.6:x=(w-text_w)/2:y=100" \
  -c:v libx264 -preset veryfast -pix_fmt yuv420p \
  -af "volume=0.5" -c:a aac \
  "$MEDIA/dub_en.mp4"

ffmpeg -v error -y -i "$MEDIA/source.mp4" -frames:v 1 -vf scale=720:-1 "$MEDIA/poster.png"

# The ladder itself comes from the production planner, not from a hand-written
# three-rung command: planLadder() reads the probe of the file this script just
# built and returns the heights, bitrates, CRF and copy/encode modes the product
# would use, and make_hls_ladder_planned.mjs encodes exactly those rungs. A
# fixture ladder sized by hand measured the runner, not the product.
node "$(cd "$(dirname "$0")" && pwd)/make_hls_ladder_planned.mjs" "$LADDER" "$MEDIA"

echo "ladder built:"
sed -n 's/^#EXT-X-STREAM-INF:\(.*\)$/\1/p' "$LADDER/master.m3u8"
for v in $(ls -d "$LADDER"/v* | sort); do
  echo -n "  $(basename "$v") first segment: "
  ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of csv=p=0 "$v/seg0.ts"
  echo -n "  $(basename "$v") segments: "
  ls "$v"/seg*.ts | wc -l
done
