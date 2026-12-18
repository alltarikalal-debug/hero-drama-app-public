#!/usr/bin/env bash
# Drives the emulator for the HLS ladder proof.
#
# Env:
#   APK        path to the QA APK built for this cell
#   PORT       the fixture server's port on the runner (default 8080)
#   CELL       name of the cell, for the log
#   SNAP_AT    space separated seconds at which to take a snapshot (default "3 6 10 16 24 34 44 54 64")
#
# The fixture server runs on the runner; `adb reverse` puts it on the device's
# own loopback, so the app's API_BASE_URL of http://127.0.0.1:PORT reaches it.
set -x
exec > >(tee -a run_log.txt) 2>&1
PORT=${PORT:-8080}
CELL=${CELL:-cell}
SNAP_AT=${SNAP_AT:-"3 6 10 16 24 34 44 54 64"}
PKG=com.shortdrama.watch

dump_logcat_on_exit() { [ -s logcat.txt ] || timeout 90 adb logcat -d > logcat.txt 2>/dev/null || true; }
trap dump_logcat_on_exit EXIT
shot() { timeout 60 adb shell screencap -p /sdcard/s.png; timeout 60 adb pull /sdcard/s.png "$1" || true; }

adb logcat -c || true
timeout 30 adb shell input keyevent KEYCODE_WAKEUP || true
timeout 30 adb shell wm size 360x800 || true
timeout 30 adb shell wm density 160 || true

# The app reaches the fixture server at 10.0.2.2, the emulator's alias for the
# runner's loopback, over the emulated NIC. This replaces adb reverse, which run
# 50109696102 measured at 2.23 Mbps - below the 720p rung, so a "fast" cell on
# that path could never climb. The ping is a note, not a gate: the app's own
# first fetch is the real proof that the alias is reachable.
timeout 30 adb shell ping -c 1 -W 2 10.0.2.2 || echo "ping to 10.0.2.2 failed; the app's own fetch will say whether it is reachable" 

timeout 170 adb install -r "$APK"
(timeout 300 adb logcat -v threadtime > logcat_live.txt 2>&1 </dev/null &)
shot "shot_${CELL}_00_before.png"

date +%s%3N > started_at_ms.txt
timeout 90 adb shell am start -n "$PKG"/.MainActivity --ez enable-impeller false

prev=0
for off in $SNAP_AT; do
  sleep $((off - prev))
  prev=$off
  shot "shot_${CELL}_$(printf %02d "$off").png"
done

timeout 30 adb shell dumpsys media.player > media_player.txt 2>/dev/null || true
timeout 90 adb logcat -d > logcat.txt 2>/dev/null || true
grep -a 'qa_player:' logcat.txt > qa_player.txt || true
wc -l qa_player.txt || true
cat qa_player.txt || true
