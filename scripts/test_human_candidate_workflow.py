#!/usr/bin/env python3
"""Candidate boundaries and real shell behavior, without Flutter/Android builds."""
import base64
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
from tempfile import TemporaryDirectory
import unittest

ROOT = Path(__file__).resolve().parent.parent
SHA = 'a' * 40
BRANCH = 'refs/heads/feat/osveny-render-refactor'


class WorkflowBoundaryTest(unittest.TestCase):
    def test_manual_pipeline_is_pinned_and_stops_after_draft(self):
        path = ROOT / '.github/workflows/human-candidate.yml'
        self.assertTrue(path.exists(), 'dedicated manual candidate workflow is missing')
        source = path.read_text()
        self.assertIn('branches: [feat/osveny-render-refactor]', source)
        self.assertIn('paths: [.github/workflows/human-candidate.yml]', source)
        self.assertIn("github.event_name == 'workflow_dispatch'", source)
        self.assertIn("github.ref == 'refs/heads/feat/osveny-render-refactor'", source)
        self.assertEqual(re.findall(r'^  ([a-z][a-z-]*):$', source.split('jobs:', 1)[1], re.M), ['human-candidate'])
        self.assertIn('ref: ${{ inputs.source_sha }}', source)
        self.assertIn('persist-credentials: false', source)
        java = source.split('      - uses: actions/setup-java@v4', 1)[1].split('      - uses:', 1)[0]
        self.assertIn('cache: gradle', java)
        self.assertEqual(source.count('bash scripts/ci_verify.sh'), 1)
        self.assertEqual(source.count('bash scripts/build_signed_human.sh'), 1)
        self.assertLess(source.index('bash scripts/validate_human_candidate.sh'), source.index('bash scripts/ci_verify.sh'))
        build = source.index('bash scripts/build_signed_human.sh')
        self.assertLess(source.index('bash scripts/ci_verify.sh'), build)
        self.assertNotIn('flutter test', source[build:])
        for forbidden in ('publish_human', 'publish-reviewed', 'visual_review', 'android_smoke', 'emulator', 'deploy-pages', 'workflow_run', 'pull_request', '--draft=false'):
            self.assertNotIn(forbidden, source)
        self.assertIn('bash scripts/inspect_human_candidate.sh', source[build:])
        self.assertIn('bash scripts/stage_human.sh', source[build:])

    def test_normal_gate_keeps_shared_build_and_draft_owners(self):
        source = (ROOT / '.github/workflows/hajnal-ci.yml').read_text()
        self.assertEqual(source.count("if: github.event_name == 'push' && github.ref == 'refs/heads/build/starter'"), 3)
        self.assertIn('bash scripts/build_signed_human.sh', source)
        self.assertIn('bash scripts/prepare_human_draft.sh', source)
        block = source.split('  build-human:', 1)[1].split('  human-apk:', 1)[0]
        self.assertNotIn('flutter build apk', block)
        self.assertIn('bash scripts/reuse_human.sh', block)
        self.assertIn('bash scripts/stage_human.sh', block)
        self.assertIn('python3 scripts/test_human_candidate_workflow.py', (ROOT / 'scripts/ci_verify.sh').read_text())


class CandidateScriptTest(unittest.TestCase):
    def setUp(self):
        self.temp = TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        (self.root / 'scripts').mkdir()
        for name in ('signing_certificate.py', 'hajnal_signer.sha256'):
            shutil.copyfile(ROOT / 'scripts' / name, self.root / 'scripts' / name)
        self.cert = (ROOT / 'scripts/hajnal_signer.sha256').read_text().strip()
        self.bin = self.root / 'bin'
        self.bin.mkdir()
        self.tools = self.root / 'android/build-tools/36.0.0'
        self.tools.mkdir(parents=True)
        self.env = dict(os.environ, PATH=f'{self.bin}:{os.environ["PATH"]}',
                        RUNNER_TEMP=str(self.root), ANDROID_HOME=str(self.root / 'android'),
                        GITHUB_SHA=SHA, GITHUB_RUN_NUMBER='42', GITHUB_RUN_ID='99',
                        GITHUB_RUN_ATTEMPT='1', GITHUB_EVENT_NAME='workflow_dispatch',
                        GITHUB_REF=BRANCH, HAJNAL_SOURCE_SHA=SHA,
                        HAJNAL_HUMAN_VERSION_CODE='131', HAJNAL_KEYSTORE_PASSWORD='secret',
                        HAJNAL_KEY_ALIAS='hajnal', HAJNAL_KEYSTORE_BASE64=base64.b64encode(b'key').decode(),
                        MOCK_CERT=self.cert, MOCK_PACKAGE='hu.elizerpist.hajnal',
                        MOCK_VERSION='131', MOCK_TARGET=SHA, MOCK_DRAFT='true')
        self.executable(self.bin / 'git', '#!/bin/sh\ncase "$1" in rev-parse) echo "${MOCK_HEAD:-$GITHUB_SHA}";; ls-remote) if [ -n "${MOCK_TAG:-}" ]; then printf "%s refs/tags/candidate\\n" "$MOCK_TAG"; fi;; *) exit 1;; esac\n')
        self.executable(self.bin / 'flutter', '#!/bin/sh\nprintf "%s\\n" "$@" > "$RUNNER_TEMP/build-args"\n[ -z "${MOCK_BUILD_FAIL:-}" ] || exit 9\nmkdir -p build/app/outputs/flutter-apk\nprintf apk > build/app/outputs/flutter-apk/app-profile.apk\n')
        self.executable(self.tools / 'apksigner', '#!/bin/sh\nprintf "Signer #1 certificate SHA-256 digest: %s\\n" "$MOCK_CERT"\n')
        self.executable(self.tools / 'aapt', '#!/bin/sh\ncase "$2" in badging) printf "package: name=\x27%s\x27 versionCode=\x27%s\x27 versionName=\x271.0\x27\\n" "$MOCK_PACKAGE" "$MOCK_VERSION";; xmltree) echo "${MOCK_MANIFEST_SHA:-$GITHUB_SHA}";; *) exit 2;; esac\n')
        self.executable(self.bin / 'gh', '#!/bin/sh\ncase "$*" in *isDraft*) echo "$MOCK_DRAFT";; *targetCommitish*) echo "$MOCK_TARGET";; *tagName*) [ -z "${MOCK_MISSING_DRAFT:-}" ] || exit 1; echo existing;; *assets*) printf "%s\\n" "${MOCK_ASSETS:-}";; *download*) mkdir -p "$RUNNER_TEMP/hajnal-reservation"; printf "commit=%s\\nrun=%s\\n" "$GITHUB_SHA" "${MOCK_RESERVATION_RUN:-$GITHUB_RUN_ID}" > "$RUNNER_TEMP/hajnal-reservation/hajnal-human-reservation.txt";; *upload*) [ -z "${MOCK_UPLOAD_FAIL:-}" ] || exit 1;; *) exit 3;; esac\n')

    def executable(self, path, source):
        path.write_text(source)
        path.chmod(0o755)

    def run_script(self, name, **overrides):
        path = ROOT / 'scripts' / name
        self.assertTrue(path.exists(), f'{name} is missing')
        return subprocess.run(['bash', str(path)], cwd=self.root, env=dict(self.env, **overrides), capture_output=True, text=True)

    def test_candidate_rejects_bad_context_sha_attempt_and_version(self):
        self.assertEqual(self.run_script('validate_human_candidate.sh').returncode, 0)
        for bad in ({'GITHUB_EVENT_NAME': 'push'}, {'GITHUB_REF': 'refs/heads/build/starter'},
                    {'HAJNAL_SOURCE_SHA': 'b' * 40}, {'HAJNAL_SOURCE_SHA': 'HEAD'},
                    {'MOCK_HEAD': 'b' * 40},
                    {'GITHUB_RUN_ATTEMPT': '2'}, {'HAJNAL_HUMAN_VERSION_CODE': '129'}, {'HAJNAL_HUMAN_VERSION_CODE': '130'},
                    {'HAJNAL_HUMAN_VERSION_CODE': '0130'}, {'HAJNAL_HUMAN_VERSION_CODE': '130; exit 0'},
                    {'HAJNAL_HUMAN_VERSION_CODE': '2100000001'}):
            with self.subTest(bad=bad):
                self.assertNotEqual(self.run_script('validate_human_candidate.sh', **bad).returncode, 0)

    def test_shared_build_uses_normal_default_or_explicit_version_and_cleans_key(self):
        for version, expected in (('', '42'), ('130', '130')):
            result = self.run_script('build_signed_human.sh', HAJNAL_HUMAN_VERSION_CODE=version)
            self.assertEqual(result.returncode, 0, result.stderr)
            args = (self.root / 'build-args').read_text().splitlines()
            self.assertEqual(args[:5], ['build', 'apk', '--profile', '--target', 'lib/main.dart'])
            self.assertEqual(args[args.index('--build-number') + 1], expected)
            self.assertIn(f'--dart-define=HAJNAL_BUILD_SHA={SHA}', args)
            self.assertFalse((self.root / 'hajnal.jks').exists())
        self.assertNotEqual(self.run_script('build_signed_human.sh', MOCK_BUILD_FAIL='1').returncode, 0)
        self.assertFalse((self.root / 'hajnal.jks').exists())
        self.assertNotEqual(self.run_script('build_signed_human.sh', MOCK_CERT='0' * 64).returncode, 0)
        self.assertFalse((self.root / 'hajnal.jks').exists())

    def test_maven_429_retry_is_bounded_delayed_and_specific(self):
        self.executable(self.bin / 'sleep', '#!/bin/sh\nprintf "%s\\n" "$1" >> "$RUNNER_TEMP/sleeps"\n')
        self.executable(self.bin / 'flutter', """#!/bin/sh
count=0
[ ! -f "$RUNNER_TEMP/attempts" ] || count=$(cat "$RUNNER_TEMP/attempts")
count=$((count + 1))
printf '%s\n' "$count" > "$RUNNER_TEMP/attempts"
if [ "$count" -le "${MOCK_FAILURES:-0}" ]; then
  printf '%s\n' "$MOCK_ERROR" >&2
  exit 9
fi
mkdir -p build/app/outputs/flutter-apk
printf apk > build/app/outputs/flutter-apk/app-profile.apk
""")
        central = "> Could not GET 'https://repo.maven.apache.org/maven2/org/jetbrains/kotlin/kotlin-stdlib/2.0.21/kotlin-stdlib-2.0.21.pom'. Received status code 429 from server: Too Many Requests"
        for failures, error, expected_count, expected_sleeps, success in (
                (2, central, '3', ['30', '60'], True),
                (9, central, '3', ['30', '60'], False),
                (9, 'ordinary compile failure', '1', [], False),
                (9, central.replace('repo.maven.apache.org', 'untrusted.invalid'), '1', [], False)):
            with self.subTest(error=error, failures=failures):
                for name in ('attempts', 'sleeps'):
                    (self.root / name).unlink(missing_ok=True)
                result = self.run_script('build_signed_human.sh', MOCK_FAILURES=str(failures), MOCK_ERROR=error)
                self.assertEqual(result.returncode == 0, success, result.stdout + result.stderr)
                self.assertEqual((self.root / 'attempts').read_text().strip(), expected_count)
                sleeps = self.root / 'sleeps'
                self.assertEqual(sleeps.read_text().splitlines() if sleeps.exists() else [], expected_sleeps)
                self.assertFalse((self.root / 'hajnal.jks').exists())

    def test_artifact_checks_package_version_sha_and_trusted_signature(self):
        self.assertEqual(self.run_script('build_signed_human.sh').returncode, 0)
        result = self.run_script('inspect_human_candidate.sh')
        self.assertEqual(result.returncode, 0, result.stderr)
        metadata = json.loads((self.root / 'hajnal-human-artifact.json').read_text())
        self.assertEqual(metadata['commit'], SHA)
        self.assertEqual(metadata['package'], 'hu.elizerpist.hajnal')
        self.assertEqual(metadata['versionCode'], 131)
        self.assertEqual(metadata['signingCertificateSha256'], self.cert)
        self.assertEqual(metadata['sha256'], hashlib.sha256(b'apk').hexdigest())
        for bad in ({'MOCK_PACKAGE': 'wrong.package'}, {'MOCK_VERSION': '129'}, {'MOCK_VERSION': '132'},
                    {'MOCK_MANIFEST_SHA': 'b' * 40}):
            self.assertNotEqual(self.run_script('inspect_human_candidate.sh', **bad).returncode, 0)
        (self.root / 'hajnal-signature.txt').write_text('Signer #1 certificate SHA-256 digest: ' + '0' * 64)
        self.assertNotEqual(self.run_script('inspect_human_candidate.sh').returncode, 0)

    def test_draft_rejects_published_or_wrong_target(self):
        self.assertEqual(self.run_script('prepare_human_draft.sh').returncode, 0)
        self.assertNotEqual(self.run_script('prepare_human_draft.sh', MOCK_DRAFT='false').returncode, 0)
        self.assertNotEqual(self.run_script('prepare_human_draft.sh', MOCK_TARGET='b' * 40).returncode, 0)
        self.assertNotEqual(self.run_script('prepare_human_draft.sh', MOCK_TAG='b' * 40).returncode, 0)

    def test_reservation_rejects_another_run_even_without_uploaded_apk(self):
        source = (ROOT / '.github/workflows/human-candidate.yml').read_text()
        block = source.split('      - name: Reserve immutable candidate draft before verification', 1)[1]
        block = block.split('        run: |\n', 1)[1].split('      - uses:', 1)[0]
        script = '\n'.join(line[10:] for line in block.splitlines())
        shutil.copyfile(ROOT / 'scripts/prepare_human_draft.sh', self.root / 'scripts/prepare_human_draft.sh')
        def reserve(**overrides):
            return subprocess.run(['bash', '-euo', 'pipefail', '-c', script], cwd=self.root,
                                  env=dict(self.env, **overrides), capture_output=True, text=True)
        self.assertEqual(reserve().returncode, 0)
        self.assertEqual(reserve(MOCK_ASSETS='hajnal-human-reservation.txt').returncode, 0)
        for bad in ({'MOCK_MISSING_DRAFT': '1'},
                    {'MOCK_ASSETS': 'hajnal-human-reservation.txt', 'MOCK_RESERVATION_RUN': '98'},
                    {'MOCK_UPLOAD_FAIL': '1'},
                    {'MOCK_ASSETS': f'hajnal_S0_HUMAN_{SHA[:12]}.apk'}):
            with self.subTest(bad=bad):
                self.assertNotEqual(reserve(**bad).returncode, 0)


if __name__ == '__main__':
    unittest.main()
