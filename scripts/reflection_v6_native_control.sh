#!/usr/bin/env bash
set -euo pipefail
out=evidence/napi-reflexio-v6/ime-native
mkdir -p "$out"
flutter test integration_test/reflection_v6_ime_test.dart -d emulator-5554 --no-pub \
  --dart-define=HAJNAL_BUILD_SHA="$GITHUB_SHA" 2>&1 | tee "$out/run.log"
awk '/^HAJNAL_V6_IME_SYNTHETIC_V1$/{capture=1} capture{print} /^HAJNAL_V6_IME_RESULT_PASS$/{exit}' "$out/run.log" > "$out/trace.txt"
grep -Fxq 'HAJNAL_V6_IME_RESULT_PASS' "$out/trace.txt"
(cd android && ./gradlew :app:assembleDebugAndroidTest --stacktrace)
adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb install -r "$(find build/app/outputs/apk/androidTest -name '*.apk' -print -quit)"
bash scripts/reflection_v6_privacy_control.sh
