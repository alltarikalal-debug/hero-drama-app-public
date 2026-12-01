#!/usr/bin/env bash
# Driven by emulator.yml inside the emulator runner. Env: TAPS, REC_SECONDS, APK
set -x
adb logcat -c || true
adb install -r "$APK"
adb shell am start -n com.shortdrama.watch/.MainActivity
sleep 5
adb shell screenrecord --time-limit "${REC_SECONDS:-60}" --bit-rate 4000000 /sdcard/rec.mp4 &
sleep 8
adb exec-out screencap -p > shot_01_launch.png
adb shell uiautomator dump /sdcard/ui.xml || true
adb pull /sdcard/ui.xml ui_01.xml || true
i=2
IFS=';' read -ra CMDS <<< "${TAPS:-}"
for c in "${CMDS[@]}"; do
  [ -z "$c" ] && continue
  echo "STEP $i: $c"
  case "$c" in
    sleep*) $c ;;
    *) adb shell $c ;;
  esac
  sleep 3
  adb exec-out screencap -p > "shot_$(printf %02d $i)_step.png"
  adb shell uiautomator dump /sdcard/ui.xml || true
  adb pull /sdcard/ui.xml "ui_$(printf %02d $i).xml" || true
  i=$((i+1))
done
sleep 4
adb shell pkill -INT screenrecord || true
sleep 5
adb pull /sdcard/rec.mp4 rec.mp4 || true
adb logcat -d > logcat.txt || true
ls -la
exit 0
