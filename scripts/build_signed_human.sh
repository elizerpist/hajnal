#!/usr/bin/env bash
set -euo pipefail
version_code="${HAJNAL_HUMAN_VERSION_CODE:-$GITHUB_RUN_NUMBER}"
[[ "$version_code" =~ ^[1-9][0-9]{0,9}$ ]]
test "$version_code" -le 2100000000
test -n "$HAJNAL_KEYSTORE_BASE64" && test -n "$HAJNAL_KEYSTORE_PASSWORD" && test -n "$HAJNAL_KEY_ALIAS"
umask 077
trap 'rm -f "$RUNNER_TEMP/hajnal.jks"' EXIT
printf '%s' "$HAJNAL_KEYSTORE_BASE64" | base64 -d > "$RUNNER_TEMP/hajnal.jks"
export HAJNAL_KEYSTORE_PATH="$RUNNER_TEMP/hajnal.jks"
export HAJNAL_BUILD_SHA="$GITHUB_SHA"
flutter build apk --profile --target lib/main.dart --build-number "$version_code" --dart-define=HAJNAL_VOICE_DIAGNOSTICS=true --dart-define=HAJNAL_HISTORY_SCROLL_FIXTURE=true --dart-define="HAJNAL_BUILD_SHA=$GITHUB_SHA"
date -u '+%Y-%m-%dT%H:%M:%SZ' > "$RUNNER_TEMP/hajnal-build-time"
tools_dir="$ANDROID_HOME/build-tools/$(ls "$ANDROID_HOME/build-tools" | sort -V | tail -1)"
"$tools_dir/apksigner" verify --verbose --print-certs build/app/outputs/flutter-apk/app-profile.apk > "$RUNNER_TEMP/hajnal-signature.txt"
python3 scripts/signing_certificate.py "$RUNNER_TEMP/hajnal-signature.txt" scripts/hajnal_signer.sha256
