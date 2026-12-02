#!/usr/bin/env python3
"""Prepare pinned offline model files for mobile builds, never at runtime."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import urllib.request


ROOT = Path(__file__).resolve().parent.parent
MANIFEST = ROOT / 'models/dictation-manifest.json'
DESTINATION = ROOT / 'build/dictation-assets/dictation'


def validate_manifest(manifest):
    expected = {
        ('whisper_base', 'ggml-base-q5_1.bin'),
        ('whisper_small', 'ggml-small-q5_1.bin'),
        ('parakeet_v3', 'encoder.int8.onnx'),
        ('parakeet_v3', 'decoder.int8.onnx'),
        ('parakeet_v3', 'joiner.int8.onnx'),
        ('parakeet_v3', 'tokens.txt'),
    }
    files = manifest.get('files', [])
    actual = [(item['engine'], item['name']) for item in files]
    if manifest.get('version') != 1 or len(actual) != len(expected) or set(actual) != expected:
        raise ValueError('Incomplete or duplicate model manifest')


def verify(path, item):
    if not path.is_file() or path.stat().st_size != item['size']:
        return False
    digest = hashlib.sha256()
    with path.open('rb') as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest() == item['sha256']


def prepare(item, destination, verify_only=False):
    engine, name, revision, repository = (item[key] for key in (
        'engine', 'name', 'revision', 'repository'
    ))
    if (engine not in {'whisper_base', 'whisper_small', 'parakeet_v3'}
            or name in {'.', '..'} or not re.fullmatch(r'[a-zA-Z0-9._-]+', name)
            or not re.fullmatch(r'[a-f0-9]{40}', revision)
            or not re.fullmatch(r'[a-zA-Z0-9._-]+/[a-zA-Z0-9._-]+', repository)
            or not re.fullmatch(r'[a-f0-9]{64}', item['sha256'])
            or not isinstance(item['size'], int) or item['size'] <= 0):
        raise ValueError('Invalid model manifest entry')
    path = destination / engine / name
    if verify(path, item):
        return
    if verify_only:
        raise ValueError(f'Model missing or corrupt: {engine}/{name}')
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_name(path.name + '.part')
    url = f'https://huggingface.co/{repository}/resolve/{revision}/{name}'
    try:
        with urllib.request.urlopen(url, timeout=120) as source, temporary.open('wb') as output:
            for chunk in iter(lambda: source.read(1024 * 1024), b''):
                output.write(chunk)
        if not verify(temporary, item):
            raise ValueError(f'Model checksum mismatch: {engine}/{name}')
        os.replace(temporary, path)
    finally:
        temporary.unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--verify-only', action='store_true')
    args = parser.parse_args()
    manifest = json.loads(MANIFEST.read_text())
    validate_manifest(manifest)
    for item in manifest['files']:
        prepare(item, DESTINATION, args.verify_only)
    if args.verify_only:
        if (DESTINATION / 'manifest.json').read_bytes() != MANIFEST.read_bytes():
            raise ValueError('Packaged manifest does not match source')
        if (DESTINATION / 'ATTRIBUTION.md').read_bytes() != (ROOT / 'models/ATTRIBUTION.md').read_bytes():
            raise ValueError('Packaged model attribution does not match source')
    else:
        temporary = DESTINATION / 'manifest.json.part'
        temporary.write_bytes(MANIFEST.read_bytes())
        os.replace(temporary, DESTINATION / 'manifest.json')
        (DESTINATION / 'ATTRIBUTION.md').write_bytes((ROOT / 'models/ATTRIBUTION.md').read_bytes())


if __name__ == '__main__':
    main()
