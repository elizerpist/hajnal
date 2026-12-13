#!/usr/bin/env bash
set -euo pipefail
mkdir -p evidence/native-audio
sha="$(cat "$RUNNER_TEMP/measured-sha")"
seek=false
if [ "$SOURCE" = candidate ]; then seek=true; fi
flutter test integration_test/voice_playback_trace_test.dart -d emulator-5554 --no-pub \
  --dart-define=HAJNAL_BUILD_SHA="$sha" --dart-define=HAJNAL_V4_EXPECT_SEEK="$seek" \
  2>&1 | tee evidence/native-audio/run.log
# flutter test removes the test app; retain its already printed, sanitized trace.
awk '/^HAJNAL_VOICE_PLAYBACK_SYNTHETIC_V1$/{capture=1} capture{print} /^result=pass backward_jump_reproduced=false original_phone_cause=unproven$/{exit}' \
  evidence/native-audio/run.log > evidence/native-audio/trace.txt
grep -Fxq 'HAJNAL_VOICE_PLAYBACK_SYNTHETIC_V1' evidence/native-audio/trace.txt
grep -Fxq "source_sha=$sha" evidence/native-audio/trace.txt
grep -Fxq 'result=pass backward_jump_reproduced=false original_phone_cause=unproven' evidence/native-audio/trace.txt
