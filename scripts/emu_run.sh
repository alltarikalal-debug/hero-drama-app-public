#!/usr/bin/env bash
# Driven by emulator.yml inside the emulator runner. Env: TAPS, REC_SECONDS, APK
set -x
exec > >(tee -a run_log.txt) 2>&1
A='timeout 60 adb'
adb logcat -c || true
shot() { timeout 60 adb shell screencap -p /sdcard/s.png; timeout 60 adb pull /sdcard/s.png "$1" || true; }
timeout 30 adb shell input keyevent KEYCODE_WAKEUP || true
timeout 170 adb install -r "$APK"
(timeout 300 adb logcat -v threadtime > logcat_live.txt 2>&1 </dev/null &)
shot shot_00_home_before_app.png
timeout 30 adb shell dumpsys power | grep -a -E 'mWakefulness|Display Power' || true
timeout 30 adb shell wm size || true
timeout 90 adb shell am start -n com.shortdrama.watch/.MainActivity --ez enable-impeller false
sleep 5
(timeout 200 adb shell screenrecord --time-limit "${REC_SECONDS:-60}" --bit-rate 4000000 /sdcard/rec.mp4 >/dev/null 2>&1 </dev/null &)
sleep 8
timeout 30 adb shell dumpsys window | grep -a -E 'mCurrentFocus|mFocusedApp' || true
shot shot_01_launch.png
timeout 90 adb shell uiautomator dump /sdcard/ui.xml || true
timeout 90 adb pull /sdcard/ui.xml ui_01.xml || true
i=2
IFS=';' read -ra CMDS <<< "${TAPS:-}"
for c in "${CMDS[@]}"; do
  [ -z "$c" ] && continue
  echo "STEP $i: $c"
  case "$c" in
    sleep*) $c ;;
    *) timeout 90 adb shell $c ;;
  esac
  sleep 3
  shot "shot_$(printf %02d $i)_step.png"
  timeout 90 adb shell uiautomator dump /sdcard/ui.xml || true
  timeout 90 adb pull /sdcard/ui.xml "ui_$(printf %02d $i).xml" || true
  i=$((i+1))
done
sleep 4
timeout 90 adb shell pkill -INT screenrecord || true
sleep 5
timeout 90 adb pull /sdcard/rec.mp4 rec.mp4 || true
timeout 90 adb logcat -d > logcat.txt || true
timeout 30 adb get-state || true
ls -la
exit 0
