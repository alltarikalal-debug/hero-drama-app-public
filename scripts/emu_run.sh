#!/usr/bin/env bash
# Driven by emulator.yml inside the emulator runner. Env: TAPS, REC_SECONDS, APK
set -x
exec > >(tee -a run_log.txt) 2>&1
A='timeout 60 adb'
adb logcat -c || true
shot() { timeout 60 adb shell screencap -p /sdcard/s.png; timeout 60 adb pull /sdcard/s.png "$1" || true; }
timeout 30 adb shell input keyevent KEYCODE_WAKEUP || true
# Display size BEFORE the app's first launch. Setting wm size after the app is
# up leaves a non-resizable window letterboxed at its old size through a
# force-stop and relaunch (run 47883635745: a 360x800 display with the app
# still drawing 320x640 in the corner), so a "360 run" measured nothing.
if [ -n "${DISPLAY_SIZE:-}" ]; then
  echo "display: setting $DISPLAY_SIZE before first launch"
  timeout 30 adb shell wm size "$DISPLAY_SIZE" || true
fi
if [ -n "${DISPLAY_DENSITY:-}" ]; then
  echo "display: setting density $DISPLAY_DENSITY"
  timeout 30 adb shell wm density "$DISPLAY_DENSITY" || true
fi
timeout 30 adb shell wm size || true
timeout 30 adb shell wm density || true
timeout 170 adb install -r "$APK"
(timeout 300 adb logcat -v threadtime > logcat_live.txt 2>&1 </dev/null &)
shot shot_00_home_before_app.png
timeout 30 adb shell dumpsys power | grep -a -E 'mWakefulness|Display Power' || true
timeout 30 adb shell wm size || true
timeout 90 adb shell am start -n com.shortdrama.watch/.MainActivity --ez enable-impeller false
# Cold-start measurement: snapshots at fixed offsets from the am start, so the
# first frame that shows the app's own UI can be read off the log instead of
# guessed. Off by default; EARLY_SNAPS=1 turns it on.
if [ -n "${EARLY_SNAPS:-}" ]; then
  for off in 1 2 3 5 8 12; do
    sleep 1
    shot "shot_early_$(printf %02d $off).png"
  done
fi
sleep 5
REC_START=$(date +%s)
(timeout 200 adb shell screenrecord --time-limit "${REC_SECONDS:-60}" --bit-rate 4000000 /sdcard/rec.mp4 >/dev/null 2>&1 </dev/null &)
sleep 8
timeout 30 adb shell dumpsys window | grep -a -E 'mCurrentFocus|mFocusedApp' || true
shot shot_01_launch.png
timeout 90 adb shell uiautomator dump /sdcard/ui.xml || true
timeout 90 adb pull /sdcard/ui.xml ui_01.xml || true
i=2
# Find a node by label in the live UI tree and print its centre "x y".
findnode() {
  rm -f q.xml
  timeout 60 adb shell uiautomator dump --compressed /sdcard/q.xml >/dev/null 2>&1 \
    || timeout 60 adb shell uiautomator dump /sdcard/q.xml >/dev/null 2>&1 || true
  timeout 60 adb pull /sdcard/q.xml q.xml >/dev/null 2>&1 || true
  python3 - "$1" <<'PYX'
import re,sys,html
want=sys.argv[1].lower()
last=want.startswith('last:')
if last: want=want[5:]
res=None
try: s=open('q.xml',encoding='utf8',errors='ignore').read()
except Exception: sys.exit(0)
for m in re.finditer(r'<node [^>]*>',s):
    n=m.group(0)
    t=re.search(r'(?:text|content-desc)="([^"]*)"',n)
    cd=re.search(r'content-desc="([^"]*)"',n); tx=re.search(r' text="([^"]*)"',n)
    lab=html.unescape((cd.group(1) if cd else '')+' '+(tx.group(1) if tx else '')).lower()
    b=re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',n)
    if want in lab and b:
        x1,y1,x2,y2=map(int,b.groups())
        if x2-x1>=318 and y2-y1>=630: continue
        res=((x1+x2)//2,(y1+y2)//2)
        if not last: break
if res: print(*res)
PYX
}
# Screen gate. A run is dispatched to walk one named screen, and a run that
# landed on a different screen still takes its snapshots, so without this the
# green would only mean "a frame was captured", not "the screen was visited".
# EXPECT_LABEL names something only that screen shows; the run fails if it never
# appears. Same rule as the snapshot count: a check that cannot fail is worse
# than none.
if [ -n "${EXPECT_LABEL:-}" ]; then
  found=""
  for n in $(seq 1 25); do
    xy=$(findnode "$EXPECT_LABEL")
    if [ -n "$xy" ]; then found="$xy"; echo "SCREEN GATE ok: '$EXPECT_LABEL' at $xy after ${n}s"; break; fi
    sleep 1
  done
  echo "screen_gate expect=$EXPECT_LABEL found=${found:-none}" >> screens.txt
  if [ -z "$found" ]; then
    echo "::error::screen gate: '$EXPECT_LABEL' never appeared, so this run did not reach the screen it was dispatched to walk. Refusing to report a green frame of the wrong screen."
    exit 1
  fi
fi
IFS=';' read -ra CMDS <<< "${TAPS:-}"
for c in "${CMDS[@]}"; do
  [ -z "$c" ] && continue
  echo "STEP $i: $c"
  quiet=0
  case "$c" in
    sleep*) $c; quiet=1 ;;
    q:ad) # tap the image ad's close X by coordinate (no labels in release)
      timeout 60 adb shell input tap ${AD_CLOSE_X:-270} ${AD_CLOSE_Y:-116}; sleep 2; quiet=1 ;;
    q:settle) # loop: dismiss ads / pick companion until Discover shows "Play now"
      for n in $(seq 1 40); do
        xy=$(findnode "Play now"); [ -n "$xy" ] && { echo "SETTLED after $n"; break; }
        xy=$(findnode "Close"); [ -n "$xy" ] && { echo "tap Close $xy"; timeout 60 adb shell input tap $xy; sleep 3; continue; }
        xy=$(findnode "Walk with"); [ -n "$xy" ] && { echo "tap Walk $xy"; timeout 60 adb shell input tap $xy; sleep 6; continue; }
        # QA builds ship no browsing image ad, so settle never taps blind
        # coordinates here; use q:ad in ad-specific runs.
        sleep 3
      done; quiet=1 ;;
    q:tapt:*) xy=$(findnode "${c#q:tapt:}"); echo "FOUND ${c#q:tapt:} -> $xy"; [ -n "$xy" ] && timeout 60 adb shell input tap $xy; quiet=1; sleep 1 ;;
    tapt:*) xy=$(findnode "${c#tapt:}"); echo "FOUND ${c#tapt:} -> $xy"; [ -n "$xy" ] && timeout 60 adb shell input tap $xy ;;
    q:snap) shot "shot_$(printf %02d $i)_snap.png"; quiet=1 ;;
    q:tap:*) timeout 90 adb shell input tap $(echo "${c#q:tap:}" | tr ',' ' '); quiet=1 ;;
    q:*) timeout 90 adb shell ${c#q:}; quiet=1 ;;
    *) timeout 90 adb shell $c ;;
  esac
  if [ "$quiet" = 0 ]; then
    sleep 2
    shot "shot_$(printf %02d $i)_step.png"
  fi
  i=$((i+1))
done
sleep 4
# REC_SECONDS has to mean what it says. The recording used to be killed the
# moment the taps finished, so record_seconds=120 produced 28 s of video
# (run 47809731572). Wait out the rest of the requested length first, capped at
# 170 s because screenrecord's own limit is where the runner stops trusting it.
REC_LIMIT=${REC_SECONDS:-60}
[ "$REC_LIMIT" -gt 170 ] && REC_LIMIT=170
REC_ELAPSED=$(( $(date +%s) - REC_START ))
REC_REMAIN=$(( REC_LIMIT - REC_ELAPSED ))
if [ "$REC_REMAIN" -gt 0 ]; then
  echo "recording: ${REC_ELAPSED}s done, waiting ${REC_REMAIN}s to reach the ${REC_LIMIT}s asked for"
  sleep "$REC_REMAIN"
fi
timeout 90 adb shell pkill -INT screenrecord || true
sleep 5
timeout 90 adb pull /sdcard/rec.mp4 rec.mp4 || true
timeout 90 adb logcat -d > logcat.txt || true
timeout 30 adb get-state || true
ls -la
exit 0
