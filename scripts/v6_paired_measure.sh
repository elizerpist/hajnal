#!/usr/bin/env bash
set -euo pipefail

# Both APKs have the same production certificate. Run the exact original
# five-scene unpolled harness, keeping raw evidence apart. Clear application
# data between runs so onboarding and fixtures start from the same state;
# this is a controlled comparison, not an upgrade/migration acceptance test.
cp "$RUNNER_TEMP/hajnal-v6-baseline-profile.apk" "$RUNNER_TEMP/hajnal-v6-preflight-profile.apk"
cp "$RUNNER_TEMP/hajnal-v6-original-profile.apk" "$RUNNER_TEMP/hajnal-v6-baseline-profile.apk"
V6_CANDIDATE_SHA='0258de7a4beb1be346721f43db6ac675c9d06a76' bash scripts/v6_candidate_measure.sh || {
  mv evidence/v6-baseline evidence/v6-paired-baseline
  exit 1
}
mv evidence/v6-baseline evidence/v6-paired-baseline
adb shell am force-stop hu.elizerpist.hajnal
if adb shell pidof hu.elizerpist.hajnal | tr -d '\r' | grep -q '[0-9]'; then
  echo 'Application still alive before comparison reset' >&2
  exit 1
fi
adb shell pm clear hu.elizerpist.hajnal | tr -d '\r' | tee evidence/v6-provenance/clear-between-runs.txt
grep -qx 'Success' evidence/v6-provenance/clear-between-runs.txt
cp "$RUNNER_TEMP/hajnal-v6-preflight-profile.apk" "$RUNNER_TEMP/hajnal-v6-baseline-profile.apk"
bash scripts/v6_candidate_measure.sh || {
  mv evidence/v6-baseline evidence/v6-paired-preflight
  exit 1
}
mv evidence/v6-baseline evidence/v6-paired-preflight
