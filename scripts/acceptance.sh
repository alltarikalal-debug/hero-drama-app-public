#!/usr/bin/env bash
# Assertion-driven acceptance driver for the hero-drama APK.
#
# Runs inside the emulator runner (see .github/workflows/acceptance.yml).
# Reads a scenario file, drives the real app with adb, and asserts on the text
# and bounds that uiautomator reports. Every step writes one line to
# acceptance-report.txt: what was asserted, what was expected, what was found,
# and PASS or FAIL. The first FAIL stops the run and exits non-zero, so a job
# that goes green means every assertion held.
#
# Env: APK (required), SCENARIO (required), PKG (default com.shortdrama.watch)
#
# Scenario syntax, one step per line, '#' comments:
#   clear                     wipe app data (a fresh install, without reinstalling)
#   launch                    start MainActivity
#   kill                      force-stop the app
#   sleep N                   wait N seconds
#   settle QUERY N            wait up to N seconds for QUERY to appear
#   expect QUERY              assert QUERY is on screen
#   expect_absent QUERY       assert QUERY is not on screen
#   tap QUERY                 tap the centre of the first match
#   type TEXT                 type into the focused field (no spaces; use %s)
#   keyevent CODE             send a key, e.g. KEYCODE_ENTER
#   tap_xy X Y                tap a coordinate
#   shot NAME                 save a screenshot (fails the step if not a real PNG,
#                             unless the build applies whole-app content protection)
#   log_has PATTERN           assert the app's own log carries PATTERN (waits up to 30s)
#   surface                   record SurfaceFlinger and gfxinfo evidence
#   prefs_has PATTERN         assert a pattern appears in the app's SharedPreferences
#   prefs_absent PATTERN      assert it does not
#   perm_absent PATTERN       assert a permission does not appear in dumpsys package
#   note TEXT                 write a line to the report, asserts nothing
#
# QUERY is a substring, matched case-insensitively against text and content-desc.
# Separate alternatives with |, e.g. "Home|Discover".

set -uo pipefail

APK=${APK:?APK is required}
SCENARIO=${SCENARIO:?SCENARIO is required}
PKG=${PKG:-com.shortdrama.watch}
REPORT=acceptance-report.txt
HERE=$(cd "$(dirname "$0")" && pwd)
UI="python3 $HERE/ui.py"

STEP=0
FAILS=0
STEPS_DECLARED=0
CHECKS_DECLARED=0
CHECKS_DONE=0
# Set when a screenshot could not be taken because the build protects its
# window. Recorded in the DONE line so nobody reads a green run as "pixels
# were checked" when the only view of the screen was the ui tree.
SCREENSHOTS_UNAVAILABLE=0
UI_DUMP_NOTE=""
: > "$REPORT"

log() { printf '%s\n' "$*" | tee -a "$REPORT"; }

# </dev/null is load-bearing: the scenario is read from stdin by the loop
# below, and any child that inherits it can swallow the rest of the file. That is
# how a 25-line scenario ran two steps and reported success.
# -k 5 is load-bearing: `timeout 120 adb` sends TERM and then waits for the
# child, so an adb that ignores TERM hangs the harness with no bound at all.
# With -k it gets KILL 5s later and the call returns.
adb_() { timeout -k 5 120 adb "$@" </dev/null; }

# A uiautomator dump of a Flutter screen is only usable when the semantics tree
# is populated. Flutter builds semantics lazily on the first accessibility
# request, so the first dump after a screen change comes back with empty
# android.view.View nodes and no text at all. Asserting on that dump is how this
# harness spent a morning declaring a healthy app had never reached its login
# gate: the assertion could not pass, on any screen, on any build.
MECH_FILE=/tmp/ui_mechanism
set_mech() { printf '%s' "$1" > "$MECH_FILE"; }
ui_mech() { cat "$MECH_FILE" 2>/dev/null || printf 'unknown'; }

xml_populated() {
  [ -s "$1" ] && grep -qE '(text|content-desc)="[^"]+' "$1"
}

# A dump only counts if THIS call wrote it.
#
# uiautomator leaves the previous /sdcard/u.xml in place when it fails
# ("ERROR: could not get idle state" on an app that never stops animating),
# so a pull after a failure hands back the screen from minutes ago. That is
# how one run reported the same splash tree 8 times in 89s while the app had
# demonstrably routed away from the splash: the first dump was real, every
# later dump failed, every later pull returned the first one, and the
# assertion could not have passed on any build. Remove the file first and
# require uiautomator to say it wrote a new one.
dump_once() {
  local file=$1 out mtime now age
  UI_DUMP_NOTE=""
  adb_ shell rm -f /sdcard/u.xml >/dev/null 2>&1
  out=$(adb_ shell uiautomator dump --compressed /sdcard/u.xml 2>&1)
  case "$out" in
    *"dumped to"*) ;;
    *) out=$(adb_ shell uiautomator dump /sdcard/u.xml 2>&1) ;;
  esac
  case "$out" in
    *"dumped to"*) ;;
    *)
      UI_DUMP_NOTE="uiautomator wrote no dump: $(printf '%s' "$out" | tr '\n' ' ' | cut -c1-160)"
      return 1 ;;
  esac
  if ! adb_ pull /sdcard/u.xml "$file" >/dev/null 2>&1; then
    UI_DUMP_NOTE="the device dump could not be pulled"
    return 1
  fi
  mtime=$(adb_ shell stat -c %Y /sdcard/u.xml 2>/dev/null | tr -d '\r')
  now=$(adb_ shell date +%s 2>/dev/null | tr -d '\r')
  case "$mtime" in ''|*[!0-9]*) mtime="" ;; esac
  case "$now" in ''|*[!0-9]*) now="" ;; esac
  if [ -z "$mtime" ] || [ -z "$now" ]; then
    UI_DUMP_NOTE="written now (device clock unavailable, freshness from rm-first)"
  else
    age=$((now - mtime))
    UI_DUMP_NOTE="${age}s old on the device"
    [ "$age" -ge -5 ] && [ "$age" -le 120 ] || return 1
  fi
  xml_populated "$file"
}

# Echoes the xml path, records how the tree was obtained in DUMP_MECHANISM, and
# returns non-zero only when three attempts all came back empty.
dump() {
  local tag=$1 file
  file=$(printf 'ui_%03d_%s.xml' "$STEP" "$tag")
  if dump_once "$file"; then set_mech "first dump, $UI_DUMP_NOTE"; printf '%s' "$file"; return 0; fi
  sleep 2
  if dump_once "$file"; then set_mech "second dump 2s later, $UI_DUMP_NOTE"; printf '%s' "$file"; return 0; fi
  adb_ shell settings put secure accessibility_enabled 1 >/dev/null 2>&1
  sleep 2
  if dump_once "$file"; then
    set_mech "third dump after accessibility_enabled=1, $UI_DUMP_NOTE"
    printf '%s' "$file"; return 0
  fi
  set_mech "none: no fresh dump after 3 attempts (last: ${UI_DUMP_NOTE:-unknown})"
  printf '%s' "$file"
  return 1
}

# A screenshot is only evidence if it is a real PNG with pixels in it. The old
# path wrote the image to the device and pulled it, and produced a zero-byte file
# that the report called "FAILED" and then carried on past. exec-out avoids the
# on-device file, and a size floor plus the PNG magic bytes prove bytes arrived.
png_ok() {
  [ -s "$1" ] || return 1
  [ "$(wc -c < "$1")" -ge 10000 ] || return 1
  [ "$(head -c8 "$1" | od -An -tx1 | tr -d ' \n')" = "89504e470d0a1a0a" ]
}

shot() {
  local name=$1 file="shot_$(printf '%03d' "$STEP")_$1.png" bytes rc dev
  timeout -k 5 120 adb exec-out screencap -p > "$file" 2>/tmp/shot1.err </dev/null
  rc=$?
  if ! png_ok "$file"; then
    # Say why it failed instead of logging a bare FAILED: on this image
    # screencap has returned zero bytes on every run so far and the report
    # never said whether adb failed or the device did.
    log "        screencap exec-out: rc=$rc, $(wc -c < "$file" 2>/dev/null) bytes, stderr: $(head -1 /tmp/shot1.err 2>/dev/null)"
    adb_ shell screencap -d 0 -p /sdcard/s.png >/dev/null 2>&1
    dev=$(adb_ shell "ls -l /sdcard/s.png" 2>/dev/null | tr -d '\r')
    log "        device screencap: ${dev:-no file on device}"
    adb_ pull /sdcard/s.png "$file" >/dev/null 2>&1
  fi
  bytes=$(wc -c < "$file" 2>/dev/null || echo 0)
  if png_ok "$file"; then
    log "        screenshot: $file ($bytes bytes)"
    return 0
  fi
  # A whole-app content-protected build cannot be screenshotted at all: the
  # app sets FLAG_SECURE, SurfaceFlinger refuses the capture ("FB is
  # protected: PERMISSION_DENIED") and screencap returns nothing. That is the
  # build behaving as designed, not a broken harness, so record it once and
  # keep going - the ui tree is the only view of the screen on such a build.
  if grep -qaE "FB is protected|captureScreen failed" logcat.txt 2>/dev/null; then
    SCREENSHOTS_UNAVAILABLE=1
    log "        no screenshot: $file is $bytes bytes because this build applies whole-app content protection (FLAG_SECURE); SurfaceFlinger refuses the capture. Screen evidence for this run is the ui tree and the app's own log lines, not pixels."
    return 0
  fi
  log "        screenshot FAILED: $file is $bytes bytes and not a usable PNG"
  return 1
}

pass() { log "  PASS  $1"; }
fail() {
  log "  FAIL  $1"
  FAILS=$((FAILS + 1))
  dump "at_failure" >/dev/null
  shot "at_failure" >/dev/null 2>&1 || true
  log "        artifacts: $(printf 'ui_%03d_at_failure.xml' "$STEP") shot_$(printf '%03d' "$STEP")_at_failure.png"
  log ""
  log "STOPPED at step $STEP. $FAILS assertion(s) failed."
  tail -n 200 logcat.txt >> "$REPORT" 2>/dev/null || true
  exit 1
}

prefs_file() { printf '/data/data/%s/shared_prefs/FlutterSharedPreferences.xml' "$PKG"; }

prefs_grep() {
  # $1 = pattern. Echoes matching lines, empty when absent.
  adb_ root >/dev/null 2>&1
  sleep 1
  adb_ shell "cat $(prefs_file) 2>/dev/null" | grep -a -E "$1"
}

settle() {
  # $1 = query, $2 = seconds. Elapsed time is measured, not counted: a single
  # uiautomator dump costs about 10s on this image, so a loop that adds 3 per
  # attempt turned a 90s limit into 6m46s and 30 dumps.
  local q=$1 limit=$2 start=$SECONDS elapsed=0 f empty=0 tries=0
  SETTLE_NOTE=""
  while [ $((SECONDS - start)) -lt "$limit" ]; do
    tries=$((tries + 1))
    elapsed=$((SECONDS - start))
    if f=$(dump settle); then
      if $UI has "$f" "$q" >/dev/null 2>&1; then
        log "        settled on '$q' after ${elapsed}s, dump $tries (ui tree: $(ui_mech))"
        return 0
      fi
      empty=0
      log "        [${elapsed}s] dump $tries: no '$q'. on screen: $($UI labels "$f" 2>/dev/null | head -8 | tr '\n' ';')"
    else
      empty=1
      log "        [${elapsed}s] dump $tries: ui tree empty ($(ui_mech))"
    fi
    sleep 3
  done
  if [ "$empty" -eq 1 ]; then
    SETTLE_NOTE="the ui tree never populated ($(ui_mech)) across $tries dumps in ${elapsed}s, so no label could be read - a harness failure to see the screen, not proof the app did not draw it"
  else
    SETTLE_NOTE="the ui tree was readable ($(ui_mech)) across $tries dumps in ${elapsed}s and never contained '$q'; last labels: $($UI labels "$f" 2>/dev/null | head -20 | tr '\n' ';')"
  fi
  return 1
}

log "== acceptance run =="
log "date:     $(date -u +%Y-%m-%dT%H:%M:%SZ)"
log "apk:      $APK"
log "apk sha:  $(sha256sum "$APK" | cut -d' ' -f1)"
log "scenario: $SCENARIO"
log "package:  $PKG"
log ""

adb_ shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
adb_ shell wm dismiss-keyguard >/dev/null 2>&1
adb_ shell settings put global window_animation_scale 0 >/dev/null 2>&1
adb_ shell settings put global transition_animation_scale 0 >/dev/null 2>&1
adb_ shell settings put global animator_duration_scale 0 >/dev/null 2>&1
adb_ logcat -c >/dev/null 2>&1
( timeout 1500 adb logcat -v threadtime > logcat.txt 2>&1 </dev/null & )

log "-- install --"
adb_ uninstall "$PKG" >/dev/null 2>&1
if ! adb_ install -r "$APK" 2>&1 | tee -a "$REPORT" | grep -q "Success"; then
  log "FAIL: the APK did not install. Nothing below this line means anything."
  exit 1
fi
log "installed"
log ""

while IFS= read -r line <&3 || [ -n "$line" ]; do
  case "$line" in ''|'#'*) continue ;; esac
  STEPS_DECLARED=$((STEPS_DECLARED + 1))
  STEP=$((STEP + 1))
  log "STEP $STEP: $line"
  verb=${line%% *}
  case "$verb" in
    expect|expect_absent|prefs_has|prefs_absent|perm_absent|log_has) CHECKS_DECLARED=$((CHECKS_DECLARED + 1)) ;;
  esac
  rest=${line#* }
  [ "$verb" = "$line" ] && rest=""

  case "$verb" in
    note)
      log "        $rest" ;;
    sleep)
      sleep "$rest" ;;
    clear)
      adb_ shell pm clear "$PKG" >/dev/null 2>&1
      adb_ shell appops set "$PKG" POST_NOTIFICATION allow >/dev/null 2>&1
      log "        app data cleared" ;;
    kill)
      adb_ shell am force-stop "$PKG" >/dev/null 2>&1 ;;
    launch)
      # The capture must be provably running before the app starts, and the
      # process start must be provable afterwards. A log with no process-start
      # line is not a capture of a launch, and treating one as evidence is how
      # a missing engine gets read as a broken app.
      pid_before=$(adb_ shell pidof "$PKG" 2>/dev/null | tr -d '\r')
      adb_ shell am start -n "$PKG/.MainActivity" >/dev/null 2>&1
      pid=""
      for _ in $(seq 1 20); do
        pid=$(adb_ shell pidof "$PKG" 2>/dev/null | tr -d '\r')
        [ -n "$pid" ] && break
        sleep 1
      done
      if [ -z "$pid" ]; then
        fail "launch: no process for $PKG after 20s - the app never started"
      else
        log "        pid $pid (before launch: ${pid_before:-none})"
        if python3 "$HERE/logwindow.py" logcat.txt "Start proc .*$PKG" 15 > /tmp/window.txt 2>/dev/null; then
          log "        capture covers the launch: process-start line present; window is 15s of wall time from it, not a line count"
          log "        --- logcat from process start, 15s ---"
          sed 's/^/        /' /tmp/window.txt >> "$REPORT"
        else
          fail "launch: logcat.txt has no process-start line for $PKG, so this capture does not cover the launch and nothing after it can be trusted"
        fi
        log "        --- engine and screen evidence, verbatim ---"
        {
          grep -m3 -iE "rendering backend|impeller" logcat.txt
          grep -m2 -iE "No existing session|deferring to the login gate" logcat.txt
          grep -m5 -iE "dlopen|UnsatisfiedLink|FATAL EXCEPTION|AndroidRuntime" logcat.txt
        } 2>/dev/null | sed 's/^/        /' >> "$REPORT" || true
      fi
      sleep 4 ;;
    shot)
      shot "$rest" || fail "shot '$rest': screencap produced no usable image" ;;
    surface)
      # Whether the app ever had a surface, independent of any log line.
      log "        --- surface evidence ---"
      {
        echo "SurfaceFlinger --list (entries naming $PKG):"
        adb_ shell dumpsys SurfaceFlinger --list 2>/dev/null | grep -a -i "$PKG" | head -10
        echo "SurfaceFlinger --list (total entries): $(adb_ shell dumpsys SurfaceFlinger --list 2>/dev/null | grep -a -c .)"
        echo "gfxinfo $PKG (head):"
        adb_ shell dumpsys gfxinfo "$PKG" 2>/dev/null | head -25
        echo "graphics backend and app state, from logcat:"
        grep -m2 -iE "rendering backend|impeller" logcat.txt
        grep -m2 -iE "No existing session|deferring to the login gate" logcat.txt
      } 2>/dev/null | sed 's/^/        /' >> "$REPORT" || true
      ;;
    settle)
      q=${rest% *}; secs=${rest##* }
      settle "$q" "$secs" || fail "settle '$q' within ${secs}s: expected it to appear, it never did. $SETTLE_NOTE" ;;
    expect)
      CHECKS_DONE=$((CHECKS_DONE + 1))
      if ! f=$(dump expect); then
        fail "expect '$rest': no usable ui tree to assert on. $(ui_mech)"
      elif out=$($UI has "$f" "$rest" 2>&1); then pass "expect '$rest' -> $out ($(ui_mech))"
      else
        log "        on screen: $($UI labels "$f" 2>/dev/null | head -20 | tr '\n' ';')"
        fail "expect '$rest': not on screen ($(ui_mech))"
      fi ;;
    expect_absent)
      CHECKS_DONE=$((CHECKS_DONE + 1))
      if ! f=$(dump absent); then
        fail "expect_absent '$rest': no usable ui tree to assert on. $(ui_mech)"
      elif out=$($UI has "$f" "$rest" 2>&1); then
        fail "expect_absent '$rest': still on screen ($out)"
      else pass "expect_absent '$rest' -> not present ($(ui_mech))"; fi ;;
    tap)
      f=$(dump tap)
      if xy=$($UI center "$f" "$rest" 2>/dev/null); then
        adb_ shell input tap "$xy" >/dev/null 2>&1
        log "        tapped '$rest' at $xy"
        sleep 2
        pass "tap '$rest'"
      else
        log "        on screen: $($UI labels "$f" 2>/dev/null | head -20 | tr '\n' ';')"
        fail "tap '$rest': no such label on screen"
      fi ;;
    type)
      adb_ shell input text "$rest" >/dev/null 2>&1
      sleep 1
      log "        typed: $rest" ;;
    keyevent)
      adb_ shell input keyevent "$rest" >/dev/null 2>&1
      sleep 1
      log "        keyevent $rest" ;;
    tap_xy)
      x=${rest% *}; y=${rest##* }
      adb_ shell input tap "$x" "$y" >/dev/null 2>&1
      sleep 2
      log "        tapped $x $y" ;;
    log_has)
      # The app's own record of what it drew, which no ui dump can give: a
      # dump can be stale or unreadable, a line the app wrote cannot be.
      CHECKS_DONE=$((CHECKS_DONE + 1))
      deadline=$((SECONDS + 30))
      out=""
      while [ "$SECONDS" -lt "$deadline" ]; do
        out=$(grep -a -m1 -F -- "$rest" logcat.txt 2>/dev/null)
        [ -n "$out" ] && break
        sleep 2
      done
      if [ -n "$out" ]; then pass "log_has '$rest' -> $(printf '%s' "$out" | cut -c1-170)"
      else fail "log_has '$rest': the app never logged it within 30s"; fi ;;
    prefs_has)
      CHECKS_DONE=$((CHECKS_DONE + 1))
      if out=$(prefs_grep "$rest"); then pass "prefs_has '$rest' -> $(printf '%s' "$out" | head -1)"
      else fail "prefs_has '$rest': not found in SharedPreferences"; fi ;;
    prefs_absent)
      CHECKS_DONE=$((CHECKS_DONE + 1))
      if out=$(prefs_grep "$rest"); then fail "prefs_absent '$rest': found $(printf '%s' "$out" | head -1)"
      else pass "prefs_absent '$rest' -> absent"; fi ;;
    perm_absent)
      CHECKS_DONE=$((CHECKS_DONE + 1))
      # Match the permission NAME, not the word. A case-insensitive substring
      # match over the whole dumpsys also hits lines about other packages and
      # about the permission as a concept: a build whose manifest removes
      # android.permission.CAMERA still printed "package=com.android.camera2"
      # and failed this check (run 47508769710, step 10). The permission is
      # always spelled android.permission.NAME, so anchor on that and stop at a
      # character that cannot continue a permission name.
      # Two-sided on purpose: the permission must be absent AND a permission
      # the app really declares must be visible in the same output. A matcher
      # that can only report "absent" passes on an empty dumpsys, a broken adb
      # call or a renamed channel, so the control is what makes a pass mean
      # something. INTERNET is declared in AndroidManifest.xml:3 and is never
      # removed, so it is always in this output when the read worked.
      dump=$(adb_ shell dumpsys package "$PKG" 2>/dev/null)
      ctl="android\.permission\.INTERNET([^A-Za-z0-9_]|$)"
      if out=$(printf '%s\n' "$dump" | grep -a -E "android\.permission\.${rest}([^A-Za-z0-9_]|$)"); then
        fail "perm_absent '$rest': still requested ($(printf '%s' "$out" | head -2 | tr '\n' ' '))"
      elif ! printf '%s\n' "$dump" | grep -aq -E "$ctl"; then
        fail "perm_absent '$rest': cannot tell - the control permission INTERNET is not in the same dumpsys ($(printf '%s' "$dump" | wc -c) bytes), so 'absent' would prove nothing"
      else pass "perm_absent '$rest' -> not requested (control: INTERNET visible)"; fi ;;
    *)
      log "  FAIL  unknown step '$verb' on line $STEP of the scenario"
      log "        The runner stops here rather than guessing: an unrecognised"
      log "        directive must never silently end a scenario."
      fail "unknown step '$verb' (line $STEP: $line)"
      log ""
      log "ABORTED. $STEP of $STEPS_DECLARED declared steps, $CHECKS_DONE checks performed."
      exit 3 ;;
  esac
done 3< "$SCENARIO"

log ""
log "DONE. $STEP of $STEPS_DECLARED steps, $CHECKS_DONE of $CHECKS_DECLARED checks performed, $FAILS failed."
if [ "$SCREENSHOTS_UNAVAILABLE" -eq 1 ]; then
  log "SCREENSHOTS: none. This build applies whole-app content protection (FLAG_SECURE), so the framebuffer cannot be captured; every shot step recorded that instead of a PNG."
fi
if [ "$CHECKS_DONE" -lt "$CHECKS_DECLARED" ]; then
  log "INCOMPLETE: $CHECKS_DECLARED checks were declared and $CHECKS_DONE ran."
  exit 4
fi
if [ "$FAILS" -gt 0 ]; then exit 1; fi
exit 0
