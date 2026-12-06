#!/usr/bin/env bash
set -euo pipefail
tools_dir="$ANDROID_HOME/build-tools/$(ls "$ANDROID_HOME/build-tools" | sort -V | tail -1)"
while read -r commit hash schema provenance; do
  echo "Signed migration fixture: $commit schema=$schema provenance=$provenance (not a publication approval)"
  short="${commit:0:12}"
  apk="hajnal_S0_HUMAN_${short}.apk"
  git merge-base --is-ancestor "$commit" "$GITHUB_SHA"
  gh release download "hajnal-s0-$short" --pattern "$apk" --dir "$RUNNER_TEMP"
  test "$(sha256sum "$RUNNER_TEMP/$apk" | cut -d' ' -f1)" = "$hash"
  "$tools_dir/apksigner" verify --verbose --print-certs "$RUNNER_TEMP/$apk" > "$RUNNER_TEMP/v4-$short-signature.txt"
  "$tools_dir/aapt" dump badging "$RUNNER_TEMP/$apk" > "$RUNNER_TEMP/v4-$short-badging.txt"
  grep -Eq "^package: name='hu.elizerpist.hajnal' " "$RUNNER_TEMP/v4-$short-badging.txt"
  python3 scripts/signing_certificate.py "$RUNNER_TEMP/v4-$short-signature.txt" scripts/hajnal_signer.sha256
done <<'EOF'
d50b06a4d368a8bb4ba35b9e9986e32b4d5b4060 4ad9ee79c1f4609d03f3a293e90553ce29b6bc1f4697cd613822b0e68aaa2887 14 signed-draft
4b6f240775ce2a42052dd8c7de42e6dcb89beb83 d49c37cf20fc195b05a8300847e7b462d25757819531956a7f83bcd5877d82e0 15 signed-draft
b4e34d40c295819c0a5a8f47844a985c4cedcc90 e40093cca0db2c1eaa69f09df4425e8a044adc31ead56e3d020b58a9fbe2f506 16 failed-human-signed-draft
23f7636b0619669f0a97cc3c696066531deafe58 11994a7c07f3fbce55ddc60da5e5b0b98189fbd56184e7b94b0b72c117e81e7d 17 failed-human-signed-draft
eccb54df2c4c85952fbeabfdb9439f5954e6f02f 25099ace752befa85c1bd39e1622afe67a7fac3790e299309b0cdc36520ecbb1 18 signed-test-draft
EOF
