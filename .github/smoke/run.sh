#!/usr/bin/env bash
APK=$1
OUT=$2
mkdir -p "$OUT"
PKG=com.mulhimfy.ayahnoor
adb wait-for-device
adb shell settings put global window_animation_scale 1
read -r W H <<<"$(adb shell wm size | grep -oE '[0-9]+x[0-9]+' | tail -1 | tr x ' ')"
D=$(adb shell wm density | grep -oE '[0-9]+' | tail -1)
echo "screen ${W}x${H} density $D"
px() { echo $(( $1 * D / 160 )); }
tap() { adb shell input tap "$(px "$1")" "$(px "$2")"; sleep "${3:-2}"; }
shot() {
  adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS >/dev/null 2>&1 || true
  adb exec-out screencap -p > "$OUT/$1.png"; echo "shot $1"
}
WD=$(( W * 160 / D ))
HD=$(( H * 160 / D ))

adb shell settings put global hide_error_dialogs 1
adb shell input keyevent KEYCODE_HOME
sleep 25
adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS >/dev/null 2>&1 || true
adb install -r "$APK" || { echo "install failed"; exit 0; }
adb logcat -c
adb shell am start -W -n $PKG/.MainActivity
sleep 10
shot 01_welcome
tap $(( WD - 70 )) $(( HD - 62 )) 3
shot 02_light
tap $(( WD - 70 )) $(( HD - 62 )) 3
shot 03_way
tap $(( WD - 70 )) $(( HD - 62 )) 4
shot 04_mushaf
adb shell input swipe "$(px 60)" "$(px $(( HD / 2 )))" "$(px $(( WD - 60 )))" "$(px $(( HD / 2 )))" 300; sleep 3
shot 05_page2
tap $(( WD / 2 )) $(( HD / 2 )) 3
shot 06_chrome
tap $(( WD * 3 / 8 )) $(( HD - 50 )) 3
shot 07_listen
tap $(( WD / 2 )) $(( HD - 45 )) 14
shot 08_playing
adb shell dumpsys media_session > "$OUT/media_session.txt" 2>&1 || true
sleep 12
shot 09_playing_later
adb shell dumpsys media_session > "$OUT/media_session_later.txt" 2>&1 || true
tap $(( WD - 40 )) $(( HD - 50 )) 3
adb shell input swipe "$(px $(( WD / 2 )))" "$(px 330)" "$(px $(( WD / 2 )))" "$(px 330)" 1400; sleep 3
shot 10_verse_bar
adb shell input keyevent KEYCODE_BACK; sleep 2
tap $(( WD / 2 )) $(( HD / 2 )) 3
tap $(( WD - 44 )) 64 4
shot 11_flipped
tap $(( WD / 2 )) $(( HD / 2 )) 3
tap $(( WD / 2 )) $(( HD / 2 )) 2
tap $(( WD * 5 / 8 )) $(( HD - 50 )) 3
shot 12_look
adb shell input keyevent KEYCODE_BACK; sleep 2
adb shell dumpsys meminfo $PKG | grep -E "TOTAL|Java Heap|Native Heap|Graphics" > "$OUT/meminfo.txt" || true
adb shell dumpsys gfxinfo $PKG > "$OUT/gfxinfo.txt" || true
adb logcat -d > "$OUT/logcat.txt"
grep -E "FATAL EXCEPTION|E/flutter|ANR in" "$OUT/logcat.txt" | head -40 > "$OUT/errors.txt" || true
echo "errors: $(wc -l < "$OUT/errors.txt")"

adb shell input keyevent KEYCODE_HOME; sleep 3
adb root >/dev/null 2>&1; sleep 3; adb wait-for-device
P=$(adb shell pidof $PKG | tr -d '\r')
[ -n "$P" ] && adb shell kill -9 $P
sleep 3
[ -n "$(adb shell pidof $PKG | tr -d '\r')" ] && echo "cold service: the app is still running"
adb logcat -c
adb shell cmd media_session dispatch play >/dev/null 2>&1 || true
sleep 6
[ -z "$(adb shell pidof $PKG | tr -d '\r')" ] && adb shell input keyevent KEYCODE_MEDIA_PLAY
sleep 20
adb logcat -d > "$OUT/cold_logcat.txt"
grep -E "Start proc [0-9]+:$PKG|AudioService|flutterEngine warmed up|[Ii]mpeller|FATAL EXCEPTION|ANR in" "$OUT/cold_logcat.txt" | head -40 > "$OUT/cold_service.txt" || true
STARTED=no; grep -qE "Start proc [0-9]+:$PKG" "$OUT/cold_logcat.txt" && STARTED=yes
ENGINE=none; grep -qE "flutterEngine warmed up|[Ii]mpeller rendering backend" "$OUT/cold_logcat.txt" && ENGINE=started
echo "cold service: process started $STARTED, flutter engine $ENGINE"

adb logcat -c
adb shell am start -W -n $PKG/.MainActivity
sleep 12
shot 13_reopened
tap $(( WD / 2 )) $(( HD / 2 )) 3
tap $(( WD * 3 / 8 )) $(( HD - 50 )) 3
tap $(( WD / 2 )) $(( HD - 45 )) 14
shot 14_playing_again
adb shell dumpsys media_session > "$OUT/media_session_reopened.txt" 2>&1 || true
tap $(( WD - 40 )) $(( HD - 50 )) 3
adb logcat -d > "$OUT/reopen_logcat.txt"
grep -E "FATAL EXCEPTION|E/flutter|ANR in" "$OUT/cold_logcat.txt" "$OUT/reopen_logcat.txt" | head -40 > "$OUT/errors_cold.txt" || true
echo "reopened: $(grep -cE "package=$PKG" "$OUT/media_session_reopened.txt") session(s), $(grep -oE "state=PLAYING|state=3[^0-9]" "$OUT/media_session_reopened.txt" | head -1)"
echo "errors after cold start: $(wc -l < "$OUT/errors_cold.txt")"
exit 0
