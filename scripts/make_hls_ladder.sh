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

mkdir -p "$LADDER/v0" "$LADDER/v1" "$LADDER/v2"
# The rungs are sized to the emulator's own link, not to production. Run
# 50115574746 measured the runner's path at 1.74 Mbps - the player pulled the
# whole 90 s episode at 360p and never had the headroom for a 2.4 Mbps 720p
# rung, so a "fast" cell could not climb however well the player behaved. These
# three rungs (about 0.4 / 0.65 / 1.15 Mbps including audio) fit inside what the
# runner can carry with headroom, so the top rung is reachable and an upshift
# means something.
ffmpeg -v error -y -i "$MEDIA/source.mp4" \
  -filter_complex "[0:v]split=3[v1][v2][v3];[v1]scale=w=640:h=360[v1o];[v2]scale=w=854:h=480[v2o];[v3]scale=w=1280:h=720[v3o]" \
  -map "[v1o]" -map "[v2o]" -map "[v3o]" -map 0:a -map 0:a -map 0:a \
  -c:v libx264 -preset veryfast -pix_fmt yuv420p -sc_threshold 0 -g 50 -keyint_min 50 \
  -b:v:0 250k -b:v:1 500k -b:v:2 1000k \
  -c:a aac -b:a 64k -ac 2 \
  -f hls -hls_time 4 -hls_playlist_type vod -hls_flags independent_segments \
  -master_pl_name master.m3u8 -var_stream_map "v:0,a:0 v:1,a:1 v:2,a:2" \
  -hls_segment_filename "$LADDER/v%v/seg%d.ts" "$LADDER/v%v/index.m3u8"

echo "ladder built:"
sed -n 's/^#EXT-X-STREAM-INF:\(.*\)$/\1/p' "$LADDER/master.m3u8"
for v in v0 v1 v2; do
  echo -n "  $v first segment: "
  ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of csv=p=0 "$LADDER/$v/seg0.ts"
done
echo -n "  segments per rung: "
for v in v0 v1 v2; do echo -n "$v=$(ls "$LADDER/$v"/seg*.ts | wc -l) "; done; echo
