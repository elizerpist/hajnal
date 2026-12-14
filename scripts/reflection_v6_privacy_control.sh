#!/usr/bin/env bash
# Run only against the dedicated synthetic CI emulator, never a user's phone.
set -euo pipefail
out=evidence/napi-reflexio-v6/privacy-native
mkdir -p "$out"
serial="${ANDROID_SERIAL:-emulator-5554}"
[ "$(adb -s "$serial" shell getprop ro.kernel.qemu | tr -d '\r')" = 1 ]
probe='hu.elizerpist.hajnal.RecentsPrivacyProbeActivity'
runner='hu.elizerpist.hajnal.test/androidx.test.runner.AndroidJUnitRunner'
remote='/sdcard/Android/data/hu.elizerpist.hajnal/files/privacy-v6'
trap 'adb -s "$serial" pull "$remote/." "$out/" || true' EXIT
run_test() {
  adb -s "$serial" shell am instrument -w -e class "hu.elizerpist.hajnal.RecentsPrivacyProbeTest#$1" "$runner" | tee "$out/$1.log"
  grep -Eq '^OK \(1 test\)' "$out/$1.log"
}
run_test twoRoutesAndLockedReturn
adb -s "$serial" shell dumpsys activity activities > "$out/effective-tasks.txt"
adb -s "$serial" shell cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME > "$out/launcher.txt"
# Keep a new synthetic task in Recents, then kill only its background process.
adb -s "$serial" shell am start -W -n "hu.elizerpist.hajnal/$probe" -f 0x18000000
adb -s "$serial" shell input keyevent KEYCODE_HOME
adb -s "$serial" shell am start -W -a android.settings.SETTINGS
adb -s "$serial" shell am kill hu.elizerpist.hajnal
pid="$(adb -s "$serial" shell pidof hu.elizerpist.hajnal | tr -d '\r' || true)"
if [ -n "$pid" ]; then
  [[ "$pid" =~ ^[0-9]+$ ]]
  process_name="$(adb -s "$serial" shell run-as hu.elizerpist.hajnal cat "/proc/$pid/cmdline" | tr -d '\000\r')"
  [ "$process_name" = hu.elizerpist.hajnal ]
  # Terminate only this synthetic emulator process, keeping its task and files.
  adb -s "$serial" shell run-as hu.elizerpist.hajnal kill -9 "$pid" || true
fi
for attempt in $(seq 1 30); do
  pid="$(adb -s "$serial" shell pidof hu.elizerpist.hajnal | tr -d '\r' || true)"
  if [ -z "$pid" ]; then break; fi
  sleep 0.1
done
[ -z "$pid" ] || { echo 'Process still alive: cannot claim process-gone capture'; exit 1; }
adb -s "$serial" shell "pidof hu.elizerpist.hajnal > '$remote/process-gone.pid' || true"
adb -s "$serial" shell input keyevent KEYCODE_APP_SWITCH
sleep 1
adb -s "$serial" shell uiautomator dump "$remote/process-gone-ui.xml"
adb -s "$serial" shell cat "$remote/process-gone-ui.xml" | grep -Fq 'id/overview_panel'
size="$(adb -s "$serial" shell wm size | tail -1 | tr -d '\r' | awk '{print $NF}')"
width="${size%x*}"
height="${size#*x}"
adb -s "$serial" shell input swipe "$((width/5))" "$((height/2))" "$((width*4/5))" "$((height/2))" 400
sleep 1
adb -s "$serial" shell screencap -p "$remote/process-gone.png"
run_test inspectProcessGoneCapture
adb -s "$serial" pull "$remote/." "$out/"
python3 - "$out" <<'PY'
import json,sys
from pathlib import Path
root=Path(sys.argv[1])
routes=json.loads((root/'routes.json').read_text())
gone=json.loads((root/'process-gone.json').read_text())
for label,frame in [('direct',routes['direct_frames'][-1]),('keyboard',routes['keyboard_frames'][-1]),('from_other_app',routes['from_other_app']),('process_gone',gone)]:
    print(label, frame['source'])
    assert frame['source'] != 'safe_system_card_or_task_not_visible', (label,'probe task not identified; inspect screenshot, do not claim launcher support')
    assert frame['D_protected_pixels'] == 0
assert gone['process_was_absent']
PY
