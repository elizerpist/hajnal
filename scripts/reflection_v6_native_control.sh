#!/usr/bin/env bash
set -euo pipefail
out=evidence/napi-reflexio-v6/ime-native
mkdir -p "$out"
# This dedicated emulator has a hardware keyboard; explicitly allow the real soft IME.
adb shell settings put secure show_ime_with_hard_keyboard 1
{
  adb shell settings get secure show_ime_with_hard_keyboard
  adb shell settings get secure default_input_method
  adb shell settings get global animator_duration_scale
} > "$out/emulator-settings.txt"
collect_os_state() {
  adb shell dumpsys input_method > "$out/input-method.txt" || true
  adb shell dumpsys window windows > "$out/windows.txt" || true
}
trap collect_os_state EXIT
ime_status=0
flutter test integration_test/reflection_v6_ime_test.dart -d emulator-5554 --no-pub \
  --dart-define=HAJNAL_BUILD_SHA="$GITHUB_SHA" 2>&1 | tee "$out/run.log" || ime_status=$?
awk '/^HAJNAL_V6_IME_SYNTHETIC_V1$/{capture=1} capture{print} /^HAJNAL_V6_IME_RESULT_PASS$/{exit}' "$out/run.log" > "$out/trace.txt"
grep -Fxq 'HAJNAL_V6_IME_RESULT_PASS' "$out/trace.txt" || ime_status=1
collect_os_state
(cd android && ./gradlew :app:assembleDebugAndroidTest --stacktrace)
adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb install -r "$(find build/app/outputs/apk/androidTest -name '*.apk' -print -quit)"
privacy_status=0
bash scripts/reflection_v6_privacy_control.sh || privacy_status=$?
printf 'ime_status=%s\nprivacy_status=%s\n' "$ime_status" "$privacy_status" > "$out/gates.txt"
[ "$ime_status" -eq 0 ] && [ "$privacy_status" -eq 0 ]
