#!/usr/bin/env bash
set -euo pipefail
tools_dir="$ANDROID_HOME/build-tools/$(ls "$ANDROID_HOME/build-tools" | sort -V | tail -1)"
while read -r commit hash; do
  short="${commit:0:12}"
  apk="hajnal_S0_HUMAN_${short}.apk"
  git merge-base --is-ancestor "$commit" "$GITHUB_SHA"
  gh release download "hajnal-s0-$short" --pattern "$apk" --dir "$RUNNER_TEMP"
  test "$(sha256sum "$RUNNER_TEMP/$apk" | cut -d' ' -f1)" = "$hash"
  "$tools_dir/apksigner" verify --verbose --print-certs "$RUNNER_TEMP/$apk" > "$RUNNER_TEMP/v4-$short-signature.txt"
  python3 scripts/signing_certificate.py "$RUNNER_TEMP/v4-$short-signature.txt" scripts/hajnal_signer.sha256
done <<'EOF'
d50b06a4d368a8bb4ba35b9e9986e32b4d5b4060 4ad9ee79c1f4609d03f3a293e90553ce29b6bc1f4697cd613822b0e68aaa2887
4b6f240775ce2a42052dd8c7de42e6dcb89beb83 d49c37cf20fc195b05a8300847e7b462d25757819531956a7f83bcd5877d82e0
EOF
