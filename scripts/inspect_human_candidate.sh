#!/usr/bin/env bash
set -euo pipefail
apk=build/app/outputs/flutter-apk/app-profile.apk
tools_dir="$ANDROID_HOME/build-tools/$(ls "$ANDROID_HOME/build-tools" | sort -V | tail -1)"
"$tools_dir/aapt" dump badging "$apk" > "$RUNNER_TEMP/hajnal-human-badging.txt"
"$tools_dir/aapt" dump xmltree "$apk" AndroidManifest.xml > "$RUNNER_TEMP/hajnal-human-manifest.txt"
grep -Fq "$GITHUB_SHA" "$RUNNER_TEMP/hajnal-human-manifest.txt"
cert="$(python3 scripts/signing_certificate.py "$RUNNER_TEMP/hajnal-signature.txt" scripts/hajnal_signer.sha256)"
python3 - "$apk" "$GITHUB_SHA" "$HAJNAL_HUMAN_VERSION_CODE" "$cert" <<'PY'
import hashlib, json, os, re, sys
from pathlib import Path
apk, sha, version, cert = sys.argv[1:]
temporary = Path(os.environ['RUNNER_TEMP'])
badging = temporary.joinpath('hajnal-human-badging.txt').read_text()
package = re.search(r"^package: name='([^']+)' versionCode='([0-9]+)' versionName='([^']+)'", badging, re.M)
assert package is not None, 'Missing APK package metadata'
assert package[1] == 'hu.elizerpist.hajnal', 'Wrong Android package'
assert int(package[2]) == int(version) > 129, 'Wrong candidate versionCode'
metadata = {'commit': sha, 'package': package[1], 'versionCode': int(package[2]),
            'versionName': package[3], 'sha256': hashlib.sha256(Path(apk).read_bytes()).hexdigest(),
            'signingCertificateSha256': cert,
            'buildTime': temporary.joinpath('hajnal-build-time').read_text().strip(),
            'run': os.environ['GITHUB_RUN_ID'], 'attempt': os.environ['GITHUB_RUN_ATTEMPT'],
            'entrypoint': 'lib/main.dart', 'candidateOnly': True}
temporary.joinpath('hajnal-human-artifact.json').write_text(json.dumps(metadata, indent=2) + '\n')
print(json.dumps(metadata, indent=2))
PY
