#!/usr/bin/env python3
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from render_download import render
from check_visual_review import check, SCREENSHOTS
from signing_certificate import certificate
import hashlib
import struct
import os
import subprocess
import fnmatch
import re
import sqlite3
import sys


class DownloadPageTest(unittest.TestCase):
    def setUp(self):
        self.directory = TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.metadata = Path(self.directory.name, 'metadata.json')
        self.page = Path(self.directory.name, 'index.html')
        self.data = {
            'commit': 'a' * 40, 'versionCode': 7,
            'sha256': 'b' * 64, 'signingCertificateSha256': 'c' * 64,
            'buildTime': '2026-11-26T15:00:00Z',
        }
        self.url = 'https://github.com/elizerpist/hajnal/releases/download/test/app.apk'

    def write(self):
        self.metadata.write_text(json.dumps(self.data))
        render(self.url, str(self.metadata), str(self.page))

    def test_idempotent_and_newer_release(self):
        self.write()
        original = self.page.read_text()
        self.write()
        self.assertEqual(original, self.page.read_text())
        self.data.update(commit='d' * 40, versionCode=8)
        self.write()
        self.assertIn('d' * 40, self.page.read_text())
        self.assertIn(self.url, self.page.read_text())

    def test_reject_rollback_and_signing_change(self):
        self.write()
        original = self.page.read_text()
        self.data.update(commit='d' * 40, versionCode=6)
        with self.assertRaises(ValueError):
            self.write()
        self.data.update(versionCode=8, signingCertificateSha256='e' * 64)
        with self.assertRaises(ValueError):
            self.write()
        self.assertEqual(original, self.page.read_text())

    def test_existing_commit_cannot_change_binary(self):
        self.write()
        original = self.page.read_text()
        self.data['sha256'] = 'f' * 64
        with self.assertRaises(ValueError):
            self.write()
        self.assertEqual(original, self.page.read_text())

    def test_invalid_or_untracked_page_fails_closed(self):
        self.data['sha256'] = 'invalid'
        with self.assertRaises(ValueError):
            self.write()
        self.data['sha256'] = 'b' * 64
        self.page.write_text('untracked existing page')
        with self.assertRaises(ValueError):
            self.write()


class SigningCertificateTest(unittest.TestCase):
    def test_legacy_and_recent_apksigner_output(self):
        fingerprint = 'ab' * 32
        self.assertEqual(certificate('Signer #1 certificate SHA-256 digest: ' + fingerprint, fingerprint), fingerprint)
        self.assertEqual(certificate('V2 Signer: certificate SHA-256 digest: ' + fingerprint.upper(), fingerprint), fingerprint)
        with self.assertRaises(ValueError):
            certificate('V2 Signer: certificate SHA-256 digest: ' + fingerprint +
                        '\nV3 Signer: certificate SHA-256 digest: ' + 'cd' * 32, fingerprint)

    def test_first_release_must_use_configured_hajnal_certificate(self):
        trusted = (Path(__file__).with_name('hajnal_signer.sha256')).read_text().strip()
        output = 'V2 Signer: certificate SHA-256 digest: ' + trusted
        self.assertEqual(certificate(output, trusted), trusted)
        with self.assertRaises(ValueError):
            certificate('V2 Signer: certificate SHA-256 digest: ' + 'cd' * 32, trusted)


class VisualReviewTest(unittest.TestCase):
    def test_v4_review_requires_both_sizes_engines_cameras_and_states(self):
        expected = {
            f'picker-water-upgrade-v4-{size}x{size}-{engine}-{camera}-{state}.png'
            for size in (1, 2)
            for engine in ('Basic', 'Extended')
            for camera in ('2D', '3D')
            for state in ('locked', 'reached')
        }
        self.assertTrue(expected.issubset(SCREENSHOTS))

    def test_review_workflow_downloads_every_required_screenshot(self):
        workflow = (Path(__file__).resolve().parent.parent / '.github/workflows/hajnal-ci.yml').read_text()
        block = workflow.split('name: Verify the reviewed candidate and its original test run', 1)[1]
        block = block.split('name: Publish the same tested APK', 1)[0]
        patterns = re.findall(r"--pattern '([^']+)'", block)
        missing = [name for name in SCREENSHOTS if not any(fnmatch.fnmatchcase(name, pattern) for pattern in patterns)]
        self.assertEqual(missing, [], f'publish-reviewed does not download {missing}')

    def test_checks_exact_commit_images_and_dimensions(self):
        with TemporaryDirectory() as temporary:
            directory = Path(temporary)
            images = {}
            for filename in SCREENSHOTS:
                size = (288, 288) if filename.startswith('launcher-mask-') else (
                    (618, 1338) if filename == 'calendar-density240.png' else (412, 892))
                png = b'\x89PNG\r\n\x1a\n' + b'\0' * 8 + struct.pack('>II', *size)
                images[filename] = png
                (directory / filename).write_bytes(png)
            review = {'commit': 'a' * 40, 'verdict': 'approved',
                      'notes': 'Compared the reference and app geometry, colors, and open state.',
                      'screenshots': {name: hashlib.sha256(images[name]).hexdigest() for name in SCREENSHOTS}}
            (directory / 'visual-review.json').write_text(json.dumps(review))
            check(temporary, 'a' * 40)
            with self.assertRaises(ValueError):
                check(temporary, 'b' * 40)
            (directory / SCREENSHOTS[0]).write_bytes(images[SCREENSHOTS[0]] + b'changed')
            with self.assertRaises(ValueError):
                check(temporary, 'a' * 40)


class EvidenceReleaseTest(unittest.TestCase):
    def test_draft_without_tag_is_idempotent_and_rejects_wrong_target(self):
        script = Path(__file__).with_name('publish_evidence.sh').resolve()
        with TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / 'evidence').mkdir()
            v5_evidence = {
                f'picker-water-upgrade-v5-{state}{suffix}'
                for state in ('compact', 'fullscreen-2d', 'fullscreen-3d', 'reward-titleless',
                              'cards-hidden', 'cards-hidden-relaunch', 'cards-restored',
                              'cards-shown-relaunch')
                for suffix in ('.png', '-ui.xml')
            }
            v5_evidence.update(
                f'picker-water-upgrade-v5-load-{engine}-{phase}{suffix}'
                for engine in ('Basic', 'Extended')
                for phase in ('before', 'after')
                for suffix in ('.png', '-ui.xml')
            )
            self.assertEqual(len(v5_evidence), 24)
            for name in (*SCREENSHOTS, *v5_evidence, 'flutter-test.log', 'android-test.log',
                         'android-night-test.log', 'artwork-test.log', 'signed-upgrade-test.log', 'v3-frame-profile.txt', 'v4-forest-test.log', 'v4-camera-test.log', 'v4-fixture-provenance.txt', 'v4-load-fixture-test.log', 'v4-load-fixture.json', 'v4-load-fixture.sha256', 'v4-load-device-profile.txt', 'v4-load-Basic-test.log', 'v4-load-Basic-framestats.txt', 'v4-load-Extended-test.log', 'v4-load-Extended-framestats.txt', 'v4-device-profile.txt', 'v4-frame-profile.txt', 'v4-camera.mp4', 'lock-logo-status.txt', 'lock-settings-status.txt', 'lock-visual-test.log', 'lock-native-test.log', 'lock-launcher-test.log',
                         'picker-before-upgrade-theme.txt', 'picker-after-upgrade-theme.txt',
                         'previous-apk-badging.txt', 'new-apk-badging.txt',
                         'previous-merged-manifest.txt', 'new-merged-manifest.txt',
                         'previous-resources.txt', 'new-resources.txt'):
                (root / 'evidence' / name).write_text('evidence')
            state = root / 'state.json'
            state.write_text(json.dumps({'exists': False, 'draft': True,
                                         'target': 'a' * 40, 'assets': [], 'creates': 0}))
            gh = root / 'gh'
            gh.write_text("""#!/usr/bin/env python3
import json, os, pathlib, sys
path = pathlib.Path(os.environ['MOCK_STATE'])
s = json.loads(path.read_text())
a = sys.argv[1:]
if a[:2] == ['release', 'view']:
    if not s['exists']: sys.exit(1)
    field = a[a.index('--json') + 1]
    if field == 'tagName': print('tag')
    elif field == 'targetCommitish': print(s['target'])
    elif field == 'isDraft': print(str(s['draft']).lower())
    elif field == 'assets': print('\\n'.join(s['assets']))
elif a[:2] == ['release', 'create']:
    s['exists'] = True
    s['creates'] += 1
elif a[:2] == ['release', 'upload']:
    s['assets'].append(pathlib.Path(a[-1]).name)
else: sys.exit(2)
path.write_text(json.dumps(s))
""")
            gh.chmod(0o755)
            git = root / 'git'
            git.write_text('#!/bin/sh\nif [ -n "$MOCK_TAG" ]; then printf "%s\\trefs/tags/test\\n" "$MOCK_TAG"; fi\nif [ -n "$MOCK_PEELED" ]; then printf "%s\\trefs/tags/test^{}\\n" "$MOCK_PEELED"; fi\n')
            git.chmod(0o755)
            env = dict(os.environ, PATH=f"{root}:{os.environ['PATH']}", MOCK_STATE=str(state),
                       GITHUB_SHA='a' * 40, GITHUB_SERVER_URL='https://github.com',
                       GITHUB_REPOSITORY='owner/repo', GITHUB_RUN_ID='1')
            for _ in range(2):
                subprocess.run(['bash', str(script)], cwd=root, env=env, check=True, capture_output=True)
            result = json.loads(state.read_text())
            self.assertEqual(result['creates'], 1)
            for name in v5_evidence:
                self.assertEqual(result['assets'].count(name), 1,
                                 f'{name} must be uploaded exactly once across both runs')
            self.assertEqual(set(result['assets']), {file.name for file in (root / 'evidence').iterdir()})
            result['target'] = 'b' * 40
            state.write_text(json.dumps(result))
            self.assertNotEqual(subprocess.run(['bash', str(script)], cwd=root, env=env,
                                               capture_output=True).returncode, 0)
            # An existing tag is authoritative, including the peeled annotated tag.
            tagged = dict(env, MOCK_TAG='c' * 40, MOCK_PEELED='a' * 40)
            self.assertEqual(subprocess.run(['bash', str(script)], cwd=root, env=tagged,
                                            capture_output=True).returncode, 0)
            tagged['MOCK_PEELED'] = 'b' * 40
            self.assertNotEqual(subprocess.run(['bash', str(script)], cwd=root, env=tagged,
                                               capture_output=True).returncode, 0)
            result.update(target='a' * 40, draft=False)
            state.write_text(json.dumps(result))
            self.assertNotEqual(subprocess.run(['bash', str(script)], cwd=root, env=env,
                                               capture_output=True).returncode, 0)


class AndroidSmokeScriptTest(unittest.TestCase):
    def test_inspection_can_recover_an_interrupted_sqlite_journal(self):
        source = (Path(__file__).resolve().parent.parent /
                  'android/app/src/androidTest/kotlin/hu/elizerpist/hajnal/StarterSmokeTest.kt').read_text()
        inspection = source.split('private fun inspectionDatabase()', 1)[1].split('private fun period()', 1)[0]
        self.assertIn('SQLiteDatabase.OPEN_READWRITE', inspection)
        self.assertNotIn('SQLiteDatabase.OPEN_READONLY', source)
        with TemporaryDirectory() as temporary:
            path = Path(temporary) / 'board.sqlite'
            with sqlite3.connect(path) as db:
                db.execute('CREATE TABLE tiles (value BLOB)')
                db.executemany('INSERT INTO tiles VALUES (?)', [(b'a' * 3000,) for _ in range(100)])
            child = '''import os, sqlite3, sys
db = sqlite3.connect(sys.argv[1])
db.execute('PRAGMA journal_mode=DELETE')
db.execute('PRAGMA cache_size=1')
db.execute('BEGIN IMMEDIATE')
db.execute('UPDATE tiles SET value=?', (b'b' * 3000,))
os._exit(0)
'''
            subprocess.run([sys.executable, '-c', child, str(path)], check=True)
            with sqlite3.connect(path.as_uri() + '?mode=ro', uri=True) as db:
                with self.assertRaises(sqlite3.OperationalError):
                    db.execute('SELECT value FROM tiles').fetchone()
            with sqlite3.connect(path) as db:
                self.assertEqual(db.execute('SELECT value FROM tiles').fetchone()[0], b'a' * 3000)

    def test_debug_test_package_is_removed_before_signed_upgrade_test(self):
        script = Path(__file__).with_name('android_smoke.sh').resolve()
        with TemporaryDirectory() as temporary:
            root = Path(temporary)
            test_apk = root / 'build/app/outputs/apk/androidTest/debug/test.apk'
            (root / 'scripts').mkdir()
            import shutil
            fixture = Path(__file__).resolve().parent.parent / 'android/app/src/androidTest/assets/v4_load_fixture.json'
            fixture_copy = root / 'android/app/src/androidTest/assets/v4_load_fixture.json'
            fixture_copy.parent.mkdir(parents=True)
            shutil.copyfile(fixture, fixture_copy)
            shutil.copyfile(Path(__file__).with_name('validate_png.py'), root / 'scripts/validate_png.py')
            test_apk.parent.mkdir(parents=True)
            test_apk.write_bytes(b'test')
            profile = root / 'build/app/outputs/flutter-apk/app-profile.apk'
            profile.parent.mkdir(parents=True)
            profile.write_bytes(b'profile')
            # N1 copies provenance from the preceding signed-candidate CI step.
            for name in ('signing_certificate.py', 'hajnal_signer.sha256'):
                shutil.copyfile(Path(__file__).with_name(name), root / 'scripts' / name)
            trusted = (root / 'scripts/hajnal_signer.sha256').read_text().strip()
            (root / 'hajnal-signature.txt').write_text(
                'Signer #1 certificate SHA-256 digest: ' + trusted + '\n')
            (root / 'candidate').mkdir()
            candidate = {'commit': 'a' * 40,
                         'sha256': hashlib.sha256(profile.read_bytes()).hexdigest(),
                         'signingCertificateSha256': trusted}
            (root / 'candidate/candidate.json').write_text(json.dumps(candidate))
            (root / 'hajnal-signed-test.apk').write_bytes(b'signed')
            (root / 'hajnal-previous.apk').write_bytes(b'previous')
            adb = root / 'adb'
            adb.write_text('''#!/bin/sh
case "$1:$2:$3" in
  shell:pm:path) [ -f "$MOCK_ROOT/$4.installed" ] && echo package:present; exit 0;;
  shell:am:instrument) echo "$*" >> "$MOCK_ROOT/instrument.log"; echo 'OK (1 test)'; exit 0;;
  shell:dumpsys:gfxinfo) echo 'Total frames rendered: 42'; exit 0;;
  shell:dumpsys:package) echo 'Package [hu.elizerpist.hajnal] versionCode=99'; exit 0;;
  exec-out:cat:*-ui.xml) echo '<hierarchy rotation="0"/>'; exit 0;;
  exec-out:*) python3 -c 'import sys,struct; sys.stdout.buffer.write(bytes.fromhex("89504e470d0a1a0a") + bytes(8) + struct.pack(">II", 412, 892))'; exit 0;;
esac
case "$1" in
  uninstall) rm -f "$MOCK_ROOT/$2.installed";;
  install)
    case "$*" in
      *hajnal-signed-test.apk) [ ! -f "$MOCK_ROOT/hu.elizerpist.hajnal.test.installed" ] || exit 1; touch "$MOCK_ROOT/hu.elizerpist.hajnal.test.installed";;
      *androidTest*) touch "$MOCK_ROOT/hu.elizerpist.hajnal.test.installed";;
      *) touch "$MOCK_ROOT/hu.elizerpist.hajnal.installed";;
    esac;;
esac
exit 0
''')
            adb.chmod(0o755)
            flutter = root / 'flutter'
            flutter.write_text('#!/bin/sh\necho artwork-passed\necho "V4_D3_PROOF size=1 cinema=(8,5) dock=(9,10) chosen-from-valid-candidates"\necho "V4_D3_PROOF size=2 cinema=(8,5) dock=(9,10) chosen-from-valid-candidates"\n')
            flutter.chmod(0o755)
            env = dict(os.environ, PATH=f"{root}:{os.environ['PATH']}",
                       MOCK_ROOT=str(root), RUNNER_TEMP=str(root))
            subprocess.run(['bash', str(script)], cwd=root, env=env,
                           check=True, capture_output=True)
            self.assertTrue((root / 'evidence/signed-upgrade-test.log').is_file())
            log = (root / 'evidence/signed-upgrade-test.log').read_text()
            calls = (root / 'instrument.log').read_text()
            for method in ('prepareValidV16Upgrade', 'verifyValidV16Upgrade', 'verifyValidV16RelaunchAndReset',
                           'captureV5NativeStatesAndHideCards', 'verifyV5HiddenCardsRelaunch', 'verifyV5ShownCardsRelaunch'):
                self.assertIn(method, calls)
            self.assertEqual(candidate, json.loads(
                (root / 'evidence/v5-native-candidate.json').read_text()))
            self.assertIn(candidate['sha256'],
                          (root / 'evidence/v5-native-apk-sha256.txt').read_text())
            self.assertIn(trusted, (root / 'evidence/v5-native-signature.txt').read_text())
            self.assertIn('hu.elizerpist.hajnal',
                          (root / 'evidence/v5-native-package.txt').read_text())
            for state in ('compact', 'fullscreen-2d', 'fullscreen-3d', 'reward-titleless',
                          'cards-hidden', 'cards-hidden-relaunch', 'cards-restored',
                          'cards-shown-relaunch'):
                name = f'picker-water-upgrade-v5-{state}'
                self.assertTrue((root / f'evidence/{name}.png').is_file())
                self.assertIn('<hierarchy', (root / f'evidence/{name}-ui.xml').read_text())
            for version in (14, 15, 16):
                self.assertIn(f'expectedWaterVersion {version}', calls)
            for commit in ('d50b06a4d368', '4b6f240775ce', 'b4e34d40c295'):
                for phase in ('before', 'after', 'relaunch'):
                    self.assertIn(f'V4 signed upgrade {commit} {phase}', log)

    def test_old_signed_candidates_reject_tampering_and_wrong_signer(self):
        script = Path(__file__).with_name('v4_upgrade_candidates.sh').resolve()
        with TemporaryDirectory() as temporary:
            import shutil
            root = Path(temporary)
            (root / 'scripts').mkdir()
            for name in ('signing_certificate.py', 'hajnal_signer.sha256'):
                shutil.copyfile(Path(__file__).with_name(name), root / 'scripts' / name)
            tools = root / 'android/build-tools/1'
            tools.mkdir(parents=True)
            cert = (root / 'scripts/hajnal_signer.sha256').read_text().strip()
            signer = tools / 'apksigner'
            signer.write_text('#!/bin/sh\nif [ -n "$MOCK_BAD_SIGNER" ]; then printf "Signer #1 certificate SHA-256 digest: %064d\\n" 0; else echo "Signer #1 certificate SHA-256 digest: $MOCK_CERT"; fi\n')
            signer.chmod(0o755)
            aapt = tools / 'aapt'
            aapt.write_text("#!/bin/sh\nif [ -n \"$MOCK_BAD_PACKAGE\" ]; then echo \"package: name='wrong.app' versionCode='1'\"; else echo \"package: name='hu.elizerpist.hajnal' versionCode='1'\"; fi\n")
            aapt.chmod(0o755)
            commands = {
                'git': '#!/bin/sh\nexit 0\n',
                'gh': '#!/bin/sh\nwhile [ "$#" -gt 0 ]; do case "$1" in --pattern) shift; name="$1";; --dir) shift; dir="$1";; esac; shift; done\nprintf apk > "$dir/$name"\n',
                'sha256sum': '#!/bin/sh\nif [ -n "$MOCK_BAD_HASH" ]; then echo bad; elif echo "$1" | grep -q d50b06a4d368; then echo "4ad9ee79c1f4609d03f3a293e90553ce29b6bc1f4697cd613822b0e68aaa2887  $1"; elif echo "$1" | grep -q b4e34d40c295; then echo "e40093cca0db2c1eaa69f09df4425e8a044adc31ead56e3d020b58a9fbe2f506  $1"; else echo "d49c37cf20fc195b05a8300847e7b462d25757819531956a7f83bcd5877d82e0  $1"; fi\n',
            }
            for name, content in commands.items():
                command = root / name
                command.write_text(content)
                command.chmod(0o755)
            env = dict(os.environ, PATH=f'{root}:{os.environ["PATH"]}',
                       ANDROID_HOME=str(root / 'android'), RUNNER_TEMP=str(root),
                       GITHUB_SHA='a' * 40, MOCK_CERT=cert)
            self.assertEqual(subprocess.run(['bash', str(script)], cwd=root, env=env,
                                            capture_output=True).returncode, 0)
            for name in ('MOCK_BAD_HASH', 'MOCK_BAD_SIGNER', 'MOCK_BAD_PACKAGE'):
                self.assertNotEqual(subprocess.run(['bash', str(script)], cwd=root,
                                                   env=dict(env, **{name: '1'}),
                                                   capture_output=True).returncode, 0)


if __name__ == '__main__':
    unittest.main()
