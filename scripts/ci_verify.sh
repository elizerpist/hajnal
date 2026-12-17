#!/usr/bin/env bash
set -euo pipefail
mkdir -p evidence
python3 scripts/test_release_tools.py
python3 scripts/test_release_candidate.py
python3 scripts/test_human_candidate_workflow.py
python3 scripts/summarize_render_refactor.py
python3 scripts/summarize_v131_handoff.py
python3 scripts/test_failed_evidence.py
python3 scripts/test_android_failure_evidence.py
python3 scripts/test_welcome_svg.py
python3 scripts/check_forest_templates.py
PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s test -p export_walkable_path_test.py
PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s test -p export_walk_hybrid_test.py
PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s test -p native_ime_harness_test.py
dart format --output=none --set-exit-if-changed lib test integration_test scripts/calendar_dst_check.dart
flutter analyze --no-pub
TZ=Europe/Budapest dart run scripts/calendar_dst_check.dart
test_args=()
if [[ -n "${HAJNAL_TEST_CONCURRENCY:-}" ]]; then
  test_args+=(--concurrency "$HAJNAL_TEST_CONCURRENCY")
fi
flutter test --no-pub --reporter expanded "${test_args[@]}" | tee evidence/flutter-test.log
dart run build_runner build
git diff --exit-code -- lib/core/database/hajnal_database.g.dart
mkdir -p "$RUNNER_TEMP/hajnal-schema"
# An explicit filename also supports the shared schema-version constant getter.
dart run drift_dev schema dump lib/core/database/hajnal_database.dart "$RUNNER_TEMP/hajnal-schema/drift_schema_v25.json"
diff -u drift_schemas/drift_schema_v25.json "$RUNNER_TEMP/hajnal-schema/drift_schema_v25.json"
