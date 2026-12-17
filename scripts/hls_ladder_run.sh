#!/usr/bin/env bash
# Drives the emulator for the HLS ladder proof.
#
# Env:
#   APK        path to the QA APK built for this cell
#   PORT       the fixture server's port on the runner (default 8080)
#   CELL       name of the cell, for the log
#   SNAP_AT    space separated seconds at which to take a snapshot (default "3 6 10 16 24 32")
#
# The fixture server runs on the runner; `adb reverse` puts it on the device's
# own loopback, so the app's API_BASE_URL of http://127.0.0.1:PORT reaches it.
set -x
exec > >(tee -a run_log.txt) 2>&1
PORT=${PORT:-8080}
CELL=${CELL:-cell}
SNAP_AT=${SNAP_AT:-"3 6 10 16 24 32"}
PKG=com.shortdrama.watch

dump_logcat_on_exit() { [ -s logcat.txt ] || timeout 90 adb logcat -d > logcat.txt 2>/dev/null || true; }
trap dump_logcat_on_exit EXIT
shot() { timeout 60 adb shell screencap -p /sdcard/s.png; timeout 60 adb pull /sdcard/s.png "$1" || true; }

adb logcat -c || true
timeout 30 adb shell input keyevent KEYCODE_WAKEUP || true
timeout 30 adb shell wm size 360x800 || true
timeout 30 adb shell wm density 160 || true

# The device's loopback must reach the runner's fixture server before the app
# is launched, or the first fetch fails and the cell proves nothing.
timeout 30 adb reverse tcp:"$PORT" tcp:"$PORT" || true
timeout 30 adb reverse --list || true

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
