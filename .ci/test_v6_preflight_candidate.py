import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest


REPO = Path(__file__).resolve().parent.parent
SCRIPT = REPO / '.ci/v6_preflight_candidate.py'


class PreflightCandidateTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        for directory in ('.ci', 'evidence', 'scripts', 'build/app/outputs/flutter-apk', 'runner'):
            (self.root / directory).mkdir(parents=True, exist_ok=True)
        shutil.copyfile(REPO / 'scripts/signing_certificate.py', self.root / 'scripts/signing_certificate.py')
        self.signer = 'a' * 64
        (self.root / 'scripts/hajnal_signer.sha256').write_text(self.signer + '\n')
        (self.root / 'runner/hajnal-signature.txt').write_text(f'Signer #1 certificate SHA-256 digest: {self.signer}\n')
        (self.root / 'runner/hajnal-build-time').write_text('2026-12-06T00:00:00Z\n')
        (self.root / 'build/app/outputs/flutter-apk/app-profile.apk').write_bytes(b'signed profile apk')
        self.patch = b'preflight patch bytes'
        (self.root / '.ci/v6-working-tree.patch').write_bytes(self.patch)
        (self.root / 'evidence/v6-preflight-patch-sha256.txt').write_text(hashlib.sha256(self.patch).hexdigest() + '  .ci/v6-working-tree.patch\n')
        (self.root / 'evidence/v6-preflight-workflow-commit.txt').write_text('b' * 40 + '\n')
        (self.root / 'evidence/v6-preflight-base-commit.txt').write_text('c' * 40 + '\n')
        self.env = dict(os.environ, GITHUB_SHA='b' * 40, GITHUB_RUN_ID='42', GITHUB_RUN_ATTEMPT='1', RUNNER_TEMP=str(self.root / 'runner'))

    def run_manifest(self):
        return subprocess.run([sys.executable, str(SCRIPT)], cwd=self.root, env=self.env, text=True, capture_output=True)

    def test_binds_preflight_identity_to_apk_signer_and_patch(self):
        result = self.run_manifest()
        self.assertEqual(0, result.returncode, result.stderr)
        manifest = json.loads(result.stdout)
        self.assertEqual('preflight', manifest['kind'])
        self.assertFalse(manifest['isReleaseCandidate'])
        self.assertEqual(hashlib.sha256(b'signed profile apk').hexdigest(), manifest['sha256'])
        self.assertEqual(self.signer, manifest['signingCertificateSha256'])
        self.assertEqual(hashlib.sha256(self.patch).hexdigest(), manifest['patchSha256'])
        self.assertEqual('b' * 40, manifest['workflowCommit'])
        self.assertEqual('c' * 40, manifest['baseCommit'])
        self.assertEqual('42', manifest['run'])
        self.assertEqual('1', manifest['attempt'])

    def test_rejects_tampered_patch_and_wrong_signer(self):
        (self.root / '.ci/v6-working-tree.patch').write_bytes(b'tampered')
        self.assertNotEqual(0, self.run_manifest().returncode)
        (self.root / '.ci/v6-working-tree.patch').write_bytes(self.patch)
        (self.root / 'scripts/hajnal_signer.sha256').write_text('d' * 64 + '\n')
        self.assertNotEqual(0, self.run_manifest().returncode)

    def test_rejects_workflow_commit_mismatch(self):
        self.env['GITHUB_SHA'] = 'e' * 40
        self.assertNotEqual(0, self.run_manifest().returncode)


if __name__ == '__main__':
    unittest.main()
