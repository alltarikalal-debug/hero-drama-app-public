#!/usr/bin/env bash
# Driven by emulator.yml inside the emulator runner. Env: TAPS, REC_SECONDS, APK
set -x
exec > >(tee -a run_log.txt) 2>&1
A='timeout 60 adb'
adb logcat -c || true
# A gate that exits early used to leave no logcat.txt at all, so a red cell
# arrived with no evidence and the death check had nothing to read. Dump the
# log on the way out, whichever exit path fires.
dump_logcat_on_exit() { [ -s logcat.txt ] || timeout 90 adb logcat -d > logcat.txt 2>/dev/null || true; }
trap dump_logcat_on_exit EXIT
shot() {
  timeout 60 adb shell screencap -p /sdcard/s.png
  timeout 60 adb pull /sdcard/s.png "$1" || true
  # A file that exists is not a frame. On 2026-12-18 a screencap taken during
  # the screen recording wrote shot_01_launch.png at 0 bytes, the snapshot gate
  # counted it as a snapshot, and the run had a "frame" nobody could look at.
  if [ ! -s "$1" ]; then
    echo "::warning::$1 is empty: screencap returned nothing, so this is not a frame"
    echo "empty_shot $1" >> screens.txt
  fi
}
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
# The override is a request, not a fact: the emulator clamps it to the AVD's
# own maximum and says nothing. On 2026-12-18 a cell dispatched at 1080x1920
# with density 480 ran at 640x1280 (Physical size: 320x640 / Override size:
# 640x1280) and the run stayed green, so every "full-resolution" still was a
# 640-wide picture of a 320-wide logical viewport - and the consent paragraph
# clipped under its own button because the logical screen was 320x427.
wm_size_out=$(timeout 30 adb shell wm size | tr -d '\r' || true)
wm_density_out=$(timeout 30 adb shell wm density | tr -d '\r' || true)
printf '%s\n%s\n' "$wm_size_out" "$wm_density_out"
effective_size=$(printf '%s\n' "$wm_size_out" | awk -F': ' '/Override size/ {print $2}' | tail -1)
[ -n "$effective_size" ] || effective_size=$(printf '%s\n' "$wm_size_out" | awk -F': ' '/Physical size/ {print $2}' | tail -1)
effective_density=$(printf '%s\n' "$wm_density_out" | awk -F': ' '/Override density/ {print $2}' | tail -1)
[ -n "$effective_density" ] || effective_density=$(printf '%s\n' "$wm_density_out" | awk -F': ' '/Physical density/ {print $2}' | tail -1)
echo "display: requested size='${DISPLAY_SIZE:-}' density='${DISPLAY_DENSITY:-}' effective size='${effective_size:-unknown}' density='${effective_density:-unknown}'"
if [ -n "${DISPLAY_SIZE:-}" ] && [ "$effective_size" != "$DISPLAY_SIZE" ]; then
  echo "::error::the emulator clamped the display: asked for $DISPLAY_SIZE, running at ${effective_size:-unknown}. Every frame in this run is the wrong size, so a still from it is not the still that was asked for."
  exit 1
fi
if [ -n "${DISPLAY_DENSITY:-}" ] && [ "$effective_density" != "$DISPLAY_DENSITY" ]; then
  echo "::error::the emulator clamped the density: asked for $DISPLAY_DENSITY, running at ${effective_density:-unknown}. The logical viewport is not the one the cell was dispatched to measure."
  exit 1
fi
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
  python3 - "$1" "${2:-sub}" <<'PYX'
import re,sys,html
want=sys.argv[1].lower()
mode=sys.argv[2] if len(sys.argv)>2 else 'sub'
last=want.startswith('last:')
if last: want=want[5:]
res=None
try: s=open('q.xml',encoding='utf8',errors='ignore').read()
except Exception: sys.exit(0)
for m in re.finditer(r'<node [^>]*>',s):
    n=m.group(0)
    t=re.search(r'(?:text|content-desc)="([^"]*)"',n)
    cd=re.search(r'content-desc="([^"]*)"',n); tx=re.search(r' text="([^"]*)"',n)
    cdl=html.unescape(cd.group(1)).lower() if cd else ''
    txl=html.unescape(tx.group(1)).lower() if tx else ''
    lab=(cdl+' '+txl).strip()
    b=re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',n)
    # A gate must match the control, not prose that contains the word: run
    # 48712498617 gated on DISCOVER and matched "...first on Discover." in the
    # picker subtitle, so a cell that never reached the shell passed its gate.
    hit=(want==cdl or want==txl) if mode=='exact' else (want in lab)
    if hit and b:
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
#
# WHEN it is checked matters as much as what. Until 2026-12-19 both gates below
# ran before the taps loop, so a gate naming a screen the walk reaches later
# could never pass: the run waited its full timeout, exited before the first
# tap, and reported "never appeared ... so this run did not reach the screen"
# when in fact the walk never started (runs 50400430080 and 50409421482 both
# died this way, and the message sent the next hour of work to the wrong place).
# The gate is now checked where the screen is supposed to be: at launch for a
# cell with no taps, after the walk for a cell that walks. A mid-walk gate is
# still q:gate:<label> in the taps, which is checked at that point in the walk.
screen_gate() {
if [ -n "${EXPECT_LABEL:-}" ]; then
  found=""
  for n in $(seq 1 25); do
    xy=$(findnode "$EXPECT_LABEL" exact)
    if [ -n "$xy" ]; then found="$xy"; echo "SCREEN GATE ok: '$EXPECT_LABEL' at $xy after ${n}s"; break; fi
    sleep 1
  done
  echo "screen_gate expect=$EXPECT_LABEL found=${found:-none}" >> screens.txt
  if [ -z "$found" ]; then
    echo "::error::screen gate: '$EXPECT_LABEL' never appeared, so this run did not reach the screen it was dispatched to walk. Refusing to report a green frame of the wrong screen."
    exit 1
  fi
fi
# Log gate. Some screens cannot be gated on a label: uiautomator cannot dump
# the tree of a Flutter screen that never goes idle, and the first-run screen
# is one of them ("could not get idle state", 24 dump attempts, ui.xml never
# written). Those screens print their own line instead, and this gate waits for
# that line in logcat. It fails the run when the line never appears, for the
# same reason the label gate does: a green frame of the wrong screen is worse
# than a red run.
if [ -n "${EXPECT_LOG:-}" ]; then
  seen=0
  for n in $(seq 1 30); do
    if grep -aqF -- "$EXPECT_LOG" logcat_live.txt; then
      seen=1; echo "SCREEN GATE (log) ok: '$EXPECT_LOG' after ${n}s"; break
    fi
    sleep 1
  done
  echo "screen_gate_log expect=$EXPECT_LOG found=$seen" >> screens.txt
  if [ "$seen" -ne 1 ]; then
    echo "::error::screen gate (log): '$EXPECT_LOG' never appeared in logcat, so this run did not reach the screen it was dispatched to walk. Refusing to report a green frame of the wrong screen."
    exit 1
  fi
fi
}
IFS=';' read -ra CMDS <<< "${TAPS:-}"
ran=0
if [ "${#CMDS[@]}" -eq 0 ]; then
  # No taps: the cell is about the screen it launches on, so gate it now.
  screen_gate
fi
for c in "${CMDS[@]}"; do
  [ -z "$c" ] && continue
  # A taps string written with "; " leaves a leading space in every command
  # after the first. Without trimming, none of the q: verbs match their case
  # arms, each one is silently handed to adb, and the cell walks nowhere while
  # still reporting success: run 48710692564 did exactly that, q:snap never
  # fired, zero snapshots were taken, and only the snapshot gate noticed.
  c="${c#"${c%%[![:space:]]*}"}"
  c="${c%"${c##*[![:space:]]}"}"
  [ -z "$c" ] && continue
  echo "STEP $i: $c"
  ran=$((ran+1))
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
    q:tapte:*) # exact-label tap, with a wait. The control, never prose that
      # contains it: on 2026-12-18 the consent paragraph's own sentence, "To
      # give your consent, tap Accept All and Continue.", was the first node
      # whose text contained the label, so tapt: tapped the middle of the
      # paragraph at 160 318 and the walk never left the consent screen - five
      # taps into prose, three snaps of one screen, and a green run. A miss is
      # fatal here for the same reason the gate is: a tap that finds nothing is
      # a walk that stopped, and a walk that stopped must not report green.
      want="${c#q:tapte:}"; xy=""
      for n in $(seq 1 20); do
        xy=$(findnode "$want" exact)
        if [ -n "$xy" ]; then echo "EXACT TAP '$want' at $xy after ${n}s"; break; fi
        sleep 1
      done
      if [ -z "$xy" ]; then
        echo "::error::exact tap target '$want' never appeared, so this cell never reached the control it was dispatched to tap. Refusing to tap blind."
        exit 1
      fi
      timeout 60 adb shell input tap $xy; quiet=1; sleep 1 ;;
    q:gate:*) xy=$(findnode "${c#q:gate:}" exact)
      if [ -z "$xy" ]; then
        echo "::error::walk gate: the label ${c#q:gate:} is not on screen at this point in the walk, so this cell never reached the screen it was dispatched to measure. Refusing to report a green frame of the wrong screen."
        exit 1
      fi
      echo "walk_gate ok: ${c#q:gate:} at $xy" | tee -a screens.txt; quiet=1 ;;
    q:check:*) xy=$(findnode "${c#q:check:}" exact); echo "walk_check ${c#q:check:} -> ${xy:-missing}" | tee -a screens.txt; quiet=1 ;;
    q:snap) shot "shot_$(printf %02d $i)_snap.png"; quiet=1 ;;
    q:tap:*) timeout 90 adb shell input tap $(echo "${c#q:tap:}" | tr ',' ' '); quiet=1 ;;
    q:*) # an unrecognised verb is a typo, not an adb call
      echo "::error::unknown taps verb in: $c. Every q: command has to match a known verb (q:tap, q:tapt, q:tapte, q:snap, q:settle, q:gate, q:check, q:ad). A verb that falls through to adb does nothing and the run looks green while it walks nowhere."
      exit 1 ;;
    *) timeout 90 adb shell $c ;;
  esac
  if [ "$quiet" = 0 ]; then
    sleep 2
    shot "shot_$(printf %02d $i)_step.png"
  fi
  i=$((i+1))
done
# A cell that walks is gated where it ARRIVES. Two things have to be true before
# that gate means anything: the loop actually executed a command, and the gate
# is asked at the end rather than at the start.
if [ "${#CMDS[@]}" -gt 0 ]; then
  if [ "$ran" -eq 0 ]; then
    echo "::error::the walk executed none of the commands it was given: TAPS was set to ${#CMDS[@]} command(s) and the loop ran nothing. Every frame in this run is the launch screen, so none of them is evidence of the screen it was dispatched to walk."
    exit 1
  fi
  screen_gate
fi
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
