#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export HAJNAL_FOREST_FINGERPRINT
HAJNAL_FOREST_FINGERPRINT="$(python3 scripts/check_forest_templates.py --fingerprint)"
flutter test --no-pub scripts/generate_forest_templates_test.dart
python3 scripts/check_forest_templates.py
