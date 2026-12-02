#!/usr/bin/env python3
"""Verify shipped offline models without loading any model into memory."""

import argparse
import hashlib
import json
from pathlib import Path
import zipfile

from prepare_dictation_models import MANIFEST, validate_manifest, verify


def verify_archive(path, items, prefix):
    with zipfile.ZipFile(path) as archive:
        names = archive.namelist()
        for item in items:
            name = prefix + item['engine'] + '/' + item['name']
            if names.count(name) != 1:
                raise ValueError(f'Missing or duplicate model: {name}')
            info = archive.getinfo(name)
            if info.file_size != item['size']:
                raise ValueError(f'Incorrect model size: {name}')
            digest = hashlib.sha256()
            with archive.open(info) as stream:
                for chunk in iter(lambda: stream.read(1024 * 1024), b''):
                    digest.update(chunk)
            if digest.hexdigest() != item['sha256']:
                raise ValueError(f'Incorrect model digest: {name}')


def main():
    parser = argparse.ArgumentParser()
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument('--apk', type=Path)
    group.add_argument('--ios-bundle', type=Path)
    group.add_argument('--aab', type=Path)
    args = parser.parse_args()
    manifest = json.loads(MANIFEST.read_text())
    validate_manifest(manifest)
    items = manifest['files']
    if args.apk:
        if args.apk.stat().st_size >= 2 * 1024 ** 3:
            raise ValueError('APK exceeds GitHub release asset limit')
        prefix = 'assets/dictation/'
        verify_archive(args.apk, items, prefix)
        with zipfile.ZipFile(args.apk) as archive:
            if archive.read(prefix + 'manifest.json') != MANIFEST.read_bytes():
                raise ValueError('Incorrect APK model manifest')
        print(f'APK size: {args.apk.stat().st_size} bytes; all model hashes match')
    elif args.aab:
        prefix = 'offline_models/assets/dictation/'
        verify_archive(args.aab, items, prefix)
        with zipfile.ZipFile(args.aab) as archive:
            if any(name.startswith('base/assets/dictation/') for name in archive.namelist()):
                raise ValueError('Models must not be in the AAB base module')
            if archive.read(prefix + 'manifest.json') != MANIFEST.read_bytes():
                raise ValueError('Incorrect AAB model manifest')
        print('Install-time asset pack model hashes match')
    else:
        root = args.ios_bundle / 'dictation'
        if (root / 'manifest.json').read_bytes() != MANIFEST.read_bytes():
            raise ValueError('Incorrect iOS model manifest')
        for item in items:
            if not verify(root / item['engine'] / item['name'], item):
                raise ValueError(f'Incorrect iOS model: {item["engine"]}/{item["name"]}')
        print('iOS bundle model hashes match')


if __name__ == '__main__':
    main()
