#!/usr/bin/env python3
"""Describe a locally built signed preflight APK; this is not a release candidate."""
import hashlib
import json
import os
from pathlib import Path
import re
import sys

sys.path.insert(0, str(Path.cwd() / 'scripts'))
from signing_certificate import certificate


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    evidence = Path('evidence')
    runner = Path(os.environ['RUNNER_TEMP'])
    workflow_commit = (evidence / 'v6-preflight-workflow-commit.txt').read_text().strip()
    base_commit = (evidence / 'v6-preflight-base-commit.txt').read_text().strip()
    if workflow_commit != os.environ['GITHUB_SHA'] or not all(
        re.fullmatch(r'[0-9a-f]{40}', value) for value in (workflow_commit, base_commit)
    ):
        raise ValueError('Preflight workflow or base commit mismatch')
    patch_sha = sha256(Path('.ci/v6-working-tree.patch'))
    if patch_sha != (evidence / 'v6-preflight-patch-sha256.txt').read_text().split()[0]:
        raise ValueError('Preflight patch hash mismatch')
    signer = certificate(
        (runner / 'hajnal-signature.txt').read_text(),
        Path('scripts/hajnal_signer.sha256').read_text().strip(),
    )
    print(json.dumps({
        'kind': 'preflight', 'isReleaseCandidate': False,
        'commit': workflow_commit, 'workflowCommit': workflow_commit,
        'baseCommit': base_commit, 'patchSha256': patch_sha,
        'run': os.environ['GITHUB_RUN_ID'], 'attempt': os.environ['GITHUB_RUN_ATTEMPT'],
        'sha256': sha256(Path('build/app/outputs/flutter-apk/app-profile.apk')),
        'signingCertificateSha256': signer,
        'buildTime': (runner / 'hajnal-build-time').read_text().strip(),
    }, indent=2))


if __name__ == '__main__':
    main()
