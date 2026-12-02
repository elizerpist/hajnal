import hashlib
import pathlib
import tempfile
import unittest
import zipfile

from prepare_dictation_models import MANIFEST, validate_manifest, verify
import json
from check_dictation_package import verify_archive


class ModelIntegrityTest(unittest.TestCase):
    def test_manifest_requires_each_model_once(self):
        manifest = json.loads(MANIFEST.read_text())
        validate_manifest(manifest)
        for files in (manifest['files'][:-1], manifest['files'] + manifest['files'][:1]):
            with self.assertRaises(ValueError):
                validate_manifest({'version': 1, 'files': files})

    def test_requires_matching_size_and_hash(self):
        with tempfile.TemporaryDirectory() as directory:
            path = pathlib.Path(directory) / 'model'
            item = {'size': 3, 'sha256': hashlib.sha256(b'abc').hexdigest()}
            self.assertFalse(verify(path, item))
            path.write_bytes(b'abc')
            self.assertTrue(verify(path, item))
            path.write_bytes(b'xyz')
            self.assertFalse(verify(path, item))
            path.write_bytes(b'abcd')
            self.assertFalse(verify(path, item))

    def test_release_archive_contains_the_complete_verified_models(self):
        item = {'engine': 'whisper_base', 'name': 'base.bin', 'size': 3,
                'sha256': hashlib.sha256(b'abc').hexdigest()}
        with tempfile.TemporaryDirectory() as directory:
            path = pathlib.Path(directory) / 'candidate.apk'
            with zipfile.ZipFile(path, 'w') as archive:
                archive.writestr('assets/dictation/whisper_base/base.bin', b'abc')
            verify_archive(path, [item], 'assets/dictation/')
            with zipfile.ZipFile(path, 'w') as archive:
                archive.writestr('assets/dictation/whisper_base/base.bin', b'xyz')
            with self.assertRaises(ValueError):
                verify_archive(path, [item], 'assets/dictation/')


if __name__ == '__main__':
    unittest.main()
