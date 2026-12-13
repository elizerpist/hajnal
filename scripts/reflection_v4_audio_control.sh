#!/usr/bin/env bash
set -euo pipefail
mkdir -p evidence/native-audio
sha="$(cat "$RUNNER_TEMP/measured-sha")"
seek=false
if [ "$SOURCE" = candidate ]; then seek=true; fi
flutter test integration_test/voice_playback_trace_test.dart -d emulator-5554 \
  --dart-define=HAJNAL_BUILD_SHA="$sha" --dart-define=HAJNAL_V4_EXPECT_SEEK="$seek" \
  2>&1 | tee evidence/native-audio/run.log
adb exec-out run-as hu.elizerpist.hajnal \
  cat /sdcard/Android/data/hu.elizerpist.hajnal/files/voice-v4-trace.txt \
  > evidence/native-audio/trace.txt
test -s evidence/native-audio/trace.txt
