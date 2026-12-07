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
            v6_evidence = {
                f'picker-water-upgrade-v6-{state}{suffix}'
                for state in ('castle-1x1-photo-second', 'castle-2x2-photo-second',
                              'castle-3x3-photo-second', 'castle-fullscreen-zoom', 'castle-after-reset')
                for suffix in ('.png', '-ui.xml')
            } | {'v6-valid-v17-water-before.txt', 'v6-valid-v17-water-after.txt',
                 'picker-water-upgrade-v6-valid-v17.png'}
            v7_evidence = {
                f'picker-water-upgrade-v7-{state}{suffix}'
                for state in ('frontier', 'leghajokikoto', 'viharkertesz', 'castle-cards',
                              'castle-tukor', 'castle-hajnal', 'castle-bastya', 'lookout-photo',
                              'weaver-picker', 'weaver-2d', 'weaver-3d')
                for suffix in ('.png', '-ui.xml')
            } | {'v7-valid-v18-water-before.txt', 'v7-valid-v18-water-after.txt'}
            for name in (*SCREENSHOTS, *v5_evidence, *v6_evidence, *v7_evidence, 'flutter-test.log', 'android-test.log',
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
            for name in v5_evidence | v6_evidence:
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
    def test_framestats_are_collected_during_the_profile_and_validated(self):
        root = Path(__file__).resolve().parent.parent
        source = (root / 'android/app/src/androidTest/kotlin/hu/elizerpist/hajnal/StarterSmokeTest.kt').read_text()
        for start, end in (('private fun profileForestLoad(', '@Test fun profileForestBasic'),
                           ('@Test fun verifyForestCameraFrames()', '@Test fun verifyForestLoadFixture'),
                           ('@Test fun verifyResetAndReward()', '@Test fun ')):
            block = source.split(start, 1)[1].split(end, 1)[0]
            self.assertIn('beginLiveFrameStats()', block)
            self.assertIn('finishLiveFrameStats(', block)
        script = (root / 'scripts/android_smoke.sh').read_text()
        self.assertNotIn('adb shell dumpsys gfxinfo', script)
        self.assertIn('pullLiveFrameStats "v4-load-$engine-framestats.txt"', script)
        self.assertIn('pullLiveFrameStats v4-frame-profile.txt', script)
        self.assertIn('pullLiveFrameStats v3-frame-profile.txt', script)

    def test_framestats_reject_missing_wrong_process_or_zero_frames(self):
        script = Path(__file__).with_name('android_smoke.sh').read_text()
        self.assertIn('pullLiveFrameStats() {', script)
        function = script.split('pullLiveFrameStats() {', 1)[1].split('\n}', 1)[0]
        good = ('HAJNAL_TARGET package=hu.elizerpist.hajnal pid=123\n'
                '** Graphics info for pid 123 [hu.elizerpist.hajnal] **\n'
                'Total frames rendered: 42\n---PROFILEDATA---\nFlags,FrameTimelineVsyncId,IntendedVsync,Vsync,InputEventId\n0,123,456,456,-10,789,\n')
        samples = ((good, True), ('No process found for: hu.elizerpist.hajnal\n', False),
                   (good.replace('pid 123 [', 'pid 456 ['), False),
                   (good.replace('rendered: 42', 'rendered: 0'), False),
                   (good.replace('---PROFILEDATA---', 'missing'), False),
                   (good.replace('0,123,456,456,-10,789,\n', ''), False))
        with TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / 'evidence').mkdir()
            for index, (sample, valid) in enumerate(samples):
                env = dict(os.environ, MOCK_FRAMESTATS=sample)
                shell = ('set -euo pipefail\nadb() { printf "%s" "$MOCK_FRAMESTATS"; }\n'
                         'pullLiveFrameStats() {' + function + '\n}\n'
                         'pullLiveFrameStats frame.txt\n')
                result = subprocess.run(['bash', '-c', shell], cwd=root, env=env, capture_output=True)
                self.assertEqual(valid, result.returncode == 0, f'sample {index}: {result.stderr!r}')

    def test_reward_relaunch_requires_decoded_matching_photo(self):
        root = Path(__file__).resolve().parent.parent
        source = (root / 'android/app/src/androidTest/kotlin/hu/elizerpist/hajnal/StarterSmokeTest.kt').read_text()
        relaunch = source.split('@Test fun verifyRewardRelaunch()', 1)[1].split('\n    }', 1)[0]
        self.assertIn('awaitDecodedRewardPhoto(', relaunch)
        self.assertIn("key='rambo_panda' AND shown=1", relaunch)
        readiness = source.split('private fun awaitDecodedRewardPhoto()', 1)[1].split('private fun ', 1)[0]
        self.assertIn('awaitDecodedPhoto("Rambópanda", "rambo_panda.png"', readiness)
        generic = source.split('private fun awaitDecodedPhoto(', 1)[1].split('private fun ', 1)[0]
        self.assertIn('By.clazz("android.widget.ImageView").desc(label)', generic)
        self.assertIn('RewardPhotoVerifier.matches(', generic)
        self.assertIn('assertTrue("Reward viewer must show the decoded $label photo", matched)', generic)
        verifier = root / 'android/app/src/androidTest/java/hu/elizerpist/hajnal/RewardPhotoVerifier.java'
        harness = root / 'scripts/tests/RewardPhotoVerifierHarness.java'
        with TemporaryDirectory() as temporary:
            subprocess.run(['javac', '-d', temporary, str(verifier), str(harness)],
                           check=True, capture_output=True)
            subprocess.run(['java', '-cp', temporary, 'hu.elizerpist.hajnal.RewardPhotoVerifierHarness'],
                           check=True, capture_output=True)

    def test_native_camera_checks_each_intermediate_viewport(self):
        root = Path(__file__).resolve().parent.parent
        source = (root / 'android/app/src/androidTest/kotlin/hu/elizerpist/hajnal/StarterSmokeTest.kt').read_text()
        camera = source.split('@Test fun verifyForestCameraFrames()', 1)[1].split('@Test fun ', 1)[0]
        for label in ('Nézet jobbra', 'Nézet balra', 'Nézet lefelé', 'Nézet felfelé'):
            self.assertIn(f'assertViewportStep("{label}"', camera)
        self.assertIn('assertArrayEquals', camera)
        step = source.split('private fun assertViewportStep(', 1)[1].split('private fun ', 1)[0]
        self.assertIn('click(label)', step)
        self.assertIn('CameraViewportVerifier.movedOne(before, after, dx, dy)', step)
        verifier = root / 'android/app/src/androidTest/java/hu/elizerpist/hajnal/CameraViewportVerifier.java'
        harness = root / 'scripts/tests/CameraViewportVerifierHarness.java'
        with TemporaryDirectory() as temporary:
            subprocess.run(['javac', '-d', temporary, str(verifier), str(harness)],
                           check=True, capture_output=True)
            subprocess.run(['java', '-cp', temporary, 'hu.elizerpist.hajnal.CameraViewportVerifierHarness'],
                           check=True, capture_output=True)

    def test_sqlite_inspection_retry_policy_on_jvm(self):
        root = Path(__file__).resolve().parent.parent
        helper = root / 'android/app/src/androidTest/java/hu/elizerpist/hajnal/InspectionReadRetry.java'
        harness = root / 'scripts/tests/InspectionReadRetryHarness.java'
        with TemporaryDirectory() as temporary:
            subprocess.run(['javac', '-d', temporary, str(helper), str(harness)],
                           check=True, capture_output=True)
            subprocess.run(['java', '-cp', temporary, 'hu.elizerpist.hajnal.InspectionReadRetryHarness'],
                           check=True, capture_output=True)

    def test_legacy_recovery_waits_for_refund_before_database_checks(self):
        root = Path(__file__).resolve().parent.parent
        source = (root / 'android/app/src/androidTest/kotlin/hu/elizerpist/hajnal/StarterSmokeTest.kt').read_text()
        recovery = source.split('private fun reclaimLegacyBoard(', 1)[1].split('private fun ', 1)[0]
        self.assertIn('Until.gone', recovery)
        self.assertIn('$expectedStock lapka', recovery)
        self.assertLess(recovery.index('$expectedStock lapka'), recovery.index('SELECT COUNT(*) FROM water_tiles'))
        for expected in ('SELECT COUNT(*) FROM water_tiles', 'SELECT count FROM water_inventory',
                         'legacy_recovery_required', "type='straight'", "type='curve'"):
            self.assertIn(expected, recovery)
        smoke = (root / 'scripts/android_smoke.sh').read_text()
        self.assertIn('water-recovery-logcat.txt', smoke)

    def test_reset_waits_for_exact_dialog_and_preserves_tap_evidence(self):
        root = Path(__file__).resolve().parent.parent
        source = (root / 'android/app/src/androidTest/kotlin/hu/elizerpist/hajnal/StarterSmokeTest.kt').read_text()
        reset = source.split('private fun resetWaterBoard()', 1)[1].split('private fun ', 1)[0]
        self.assertIn('Visszaállítod a pályát?', reset)
        self.assertIn('android.widget.Button', reset)
        self.assertIn('Pálya visszaállítása', reset)
        self.assertIn('Until.gone', reset)
        self.assertEqual(1, reset.count('device.click('))
        self.assertIn('SELECT COUNT(*) FROM water_milestones', reset)
        self.assertIn('SELECT COUNT(*) FROM water_tiles', reset)
        self.assertNotIn('click("Reset"); click("Pálya visszaállítása")', source)
        script = (root / 'scripts/android_smoke.sh').read_text()
        failure = script.split('capture_android_failure() {', 1)[1].split('\n}', 1)[0]
        for name in ('water-reset-before.png', 'water-reset-before-ui.xml',
                     'water-reset-after.png', 'water-reset-after-ui.xml', 'water-reset.txt'):
            self.assertIn(name, failure)

    def test_android_scrolling_requires_complete_safe_reward_targets(self):
        root = Path(__file__).resolve().parent.parent
        source = (root / 'android/app/src/androidTest/kotlin/hu/elizerpist/hajnal/StarterSmokeTest.kt').read_text()
        helper = source.split('private fun clickEnabledScrolling(', 1)[1].split('private fun newCalendar(', 1)[0]
        self.assertIn('displayMetrics.density', helper)
        self.assertIn('bounds.top > safeTop', helper)
        self.assertIn('bounds.bottom <= safeBottom', helper)
        self.assertIn('bounds.width() >= minimumTouch', helper)
        self.assertIn('bounds.height() >= minimumTouch', helper)
        for label in ('Rambópanda', 'A nagy fogás', 'Befőzött hajnal', 'A gróf tükre', 'Bástyalépés'):
            self.assertIn(f'"{label}"', helper)

    def test_station_size_selection_is_safe_and_preserves_one_tap_evidence(self):
        root = Path(__file__).resolve().parent.parent
        source = (root / 'android/app/src/androidTest/kotlin/hu/elizerpist/hajnal/StarterSmokeTest.kt').read_text()
        deploy = source.split('private fun deployWaterStation(', 1)[1].split('private fun ', 1)[0]
        self.assertIn('clickEnabledScrolling("${size}×${size}", exact = true, stationSizeEvidence = "$key-size-$size")', deploy)
        self.assertIn('awaitDatabase(', deploy)
        helper = source.split('private fun captureStationSizeTap(', 1)[1].split('private fun ', 1)[0]
        self.assertIn('captureLiveUi("water-station-$stationSizeEvidence-before")', helper)
        self.assertIn('captureLiveUi("water-station-$stationSizeEvidence-after")', helper)
        self.assertIn('bounds=', helper)
        self.assertIn('safeTop=', helper)
        self.assertIn('safeBottom=', helper)
        self.assertEqual(1, helper.count('device.click('))
        scrolling = source.split('private fun clickEnabledScrolling(', 1)[1].split('private fun newCalendar(', 1)[0]
        self.assertIn('stationSizeEvidence != null', scrolling)
        self.assertIn('captureStationSizeTap(', scrolling)
        script = (root / 'scripts/android_smoke.sh').read_text()
        failure = script.split('capture_android_failure() {', 1)[1].split('\n}', 1)[0]
        self.assertIn('water-station-', failure)
        with TemporaryDirectory() as temporary:
            target = Path(temporary)
            (target / 'evidence').mkdir()
            fake = '''adb() {
              case "$*" in
                'shell test -s '*water-station-vampirkastely-size-2*) return 0;;
                'shell test -s '*) return 1;;
                'exec-out cat '*) printf 'from-device:%s' "$3";;
                *) return 0;;
              esac
            }
            '''
            subprocess.run(['bash', '-c', fake + '\ncapture_android_failure() {' + failure + '\n}\ncapture_android_failure'],
                           cwd=target, check=True, capture_output=True)
            for suffix in ('.txt', '-before.png', '-before-ui.xml', '-after.png', '-after-ui.xml'):
                name = f'water-station-vampirkastely-size-2{suffix}'
                self.assertIn(name, (target / 'evidence' / name).read_text())

    def test_locked_cinema_selection_requires_fresh_road_preview(self):
        root = Path(__file__).resolve().parent.parent
        source = (root / 'android/app/src/androidTest/kotlin/hu/elizerpist/hajnal/StarterSmokeTest.kt').read_text()
        test = source.split('@Test fun verifyResetAndReward()', 1)[1].split('@Test fun ', 1)[0]
        locked = test.split('tapVisibleCinema("Kertmozi, a kép zárolva")', 1)[1]
        self.assertIn('find("Törlés")', locked)
        self.assertIn('assertFalse("Selecting locked cinema clears the road preview"', locked)
        self.assertIn('click("7. sor, 8. oszlop, választható útvég")', locked)
        self.assertLess(locked.index('assertFalse("Selecting locked cinema clears the road preview"'),
                        locked.index('click("7. sor, 8. oszlop, választható útvég")'))
        self.assertLess(locked.index('click("7. sor, 8. oszlop, választható útvég")'),
                        locked.index('clickEnabledScrolling("Lerakom a lapkát")'))

    def test_failed_upgrade_placement_preserves_single_tap_evidence(self):
        root = Path(__file__).resolve().parent.parent
        source = (root / 'android/app/src/androidTest/kotlin/hu/elizerpist/hajnal/StarterSmokeTest.kt').read_text()
        placement = source.split('private fun capturePlacementTap(', 1)[1].split('private fun ', 1)[0]
        self.assertIn('$evidencePrefix-$stage', placement)
        self.assertIn('snapshot("before")', placement)
        self.assertIn('snapshot("after")', placement)
        self.assertEqual(1, placement.count('device.click('))
        self.assertIn('bounds=', placement)
        self.assertIn('revision', placement)
        self.assertIn('water_tiles', placement)
        self.assertIn('water_inventory', placement)
        script = (root / 'scripts/android_smoke.sh').read_text()
        failure = script.split('capture_android_failure() {', 1)[1].split('\n}', 1)[0]
        for name in ('picker-water-upgrade-preview.png',
                     'picker-water-upgrade-placement-before',
                     'picker-water-upgrade-placement-after',
                     'picker-water-upgrade-placement.txt'):
            self.assertIn(name, failure)
        names = ('picker-water-upgrade-preview.png', 'picker-water-upgrade-placement.txt',
                 'picker-water-upgrade-placement-before.png', 'picker-water-upgrade-placement-before-ui.xml',
                 'picker-water-upgrade-placement-after.png', 'picker-water-upgrade-placement-after-ui.xml',
                 'water-reset-before.png', 'water-reset-before-ui.xml', 'water-reset-after.png',
                 'water-reset-after-ui.xml', 'water-reset.txt')
        with TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / 'evidence').mkdir()
            # Exercise the real collector with only the requested device files present.
            fake = '''adb() {
              case "$*" in
                'shell test -s '*picker-water-upgrade-preview.png|'shell test -s '*picker-water-upgrade-placement*|'shell test -s '*water-reset*) return 0;;
                'shell test -s '*) return 1;;
                'exec-out cat '*) printf 'from-device:%s' "$3";;
                *) return 0;;
              esac
            }
            '''
            subprocess.run(['bash', '-c', fake + '\ncapture_android_failure() {' + failure + '\n}\ncapture_android_failure'],
                           cwd=root, check=True, capture_output=True)
            for name in names:
                self.assertIn(name, (root / 'evidence' / name).read_text())

    def test_road_placement_records_selected_cell_and_single_tap_evidence(self):
        root = Path(__file__).resolve().parent.parent
        source = (root / 'android/app/src/androidTest/kotlin/hu/elizerpist/hajnal/StarterSmokeTest.kt').read_text()
        place = source.split('private fun placeStraight(', 1)[1].split('private fun ', 1)[0]
        self.assertIn('val evidencePrefix = "water-placement-c$column-r$row"', place)
        self.assertIn('selectRoadTarget(column, row)', place)
        selection = source.split('private fun selectRoadTarget(', 1)[1].split('private fun ', 1)[0]
        self.assertIn('előnézet', selection)
        self.assertIn('választható útvég', selection)
        self.assertIn('captureLiveUi("$evidencePrefix-selected")', place)
        self.assertIn('placementPrefix = evidencePrefix', place)
        self.assertIn('awaitDatabase(', place)
        self.assertLess(place.index('selectRoadTarget(column, row)'), place.index('placementPrefix = evidencePrefix'))
        placement = source.split('private fun capturePlacementTap(', 1)[1].split('private fun ', 1)[0]
        self.assertIn('snapshot("before")', placement)
        self.assertIn('snapshot("after")', placement)
        self.assertEqual(1, placement.count('device.click('))
        script = (root / 'scripts/android_smoke.sh').read_text()
        failure = script.split('capture_android_failure() {', 1)[1].split('\n}', 1)[0]
        self.assertIn('water-placement-c*-r*', failure)
        with TemporaryDirectory() as temporary:
            target = Path(temporary)
            (target / 'evidence').mkdir()
            fake = '''adb() {
              case "$*" in
                'shell ls -1 '*water-placement-c*)
                  printf '%s\\n' '/sdcard/Android/data/hu.elizerpist.hajnal/files/water-placement-c6-r6-before.png' '/sdcard/Android/data/hu.elizerpist.hajnal/files/water-placement-c6-r6.txt';;
                'shell test -s '*) return 1;;
                'exec-out cat '*) printf 'from-device:%s' "$3";;
                *) return 0;;
              esac
            }
            '''
            subprocess.run(['bash', '-c', fake + '\ncapture_android_failure() {' + failure + '\n}\ncapture_android_failure'],
                           cwd=target, check=True, capture_output=True)
            for suffix in ('-before.png', '.txt'):
                name = f'water-placement-c6-r6{suffix}'
                self.assertIn(name, (target / 'evidence' / name).read_text())

    def test_inspection_can_recover_an_interrupted_sqlite_journal(self):
        source = (Path(__file__).resolve().parent.parent /
                  'android/app/src/androidTest/kotlin/hu/elizerpist/hajnal/StarterSmokeTest.kt').read_text()
        fixture = source.split('private fun fixtureDatabase()', 1)[1].split('private fun <T> inspectDatabase', 1)[0]
        inspection = source.split('private fun <T> inspectDatabase', 1)[1].split('private fun period()', 1)[0]
        self.assertIn('SQLiteDatabase.OPEN_READWRITE', fixture)
        self.assertIn('SQLiteDatabase.OPEN_READONLY', inspection)
        self.assertIn('error is SQLiteException', inspection)
        self.assertIn('InspectionReadRetry.isTransientJournal(error.message)', inspection)
        self.assertNotIn('inspectionDatabase()', source)
        self.assertNotRegex(source, r'inspectDatabase\s*\{\s*db\s*->\s*(?:db\.beginTransaction|db\.execSQL)')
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
            with sqlite3.connect(path.as_uri() + '?mode=ro', uri=True) as db:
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
            (root / 'hajnal_S0_HUMAN_23f7636b0619.apk').write_bytes(b'v17')
            adb = root / 'adb'
            adb.write_text('''#!/bin/sh
echo "$*" >> "$MOCK_ROOT/adb.log"
case "$1:$2:$3" in
  shell:pm:path) [ -f "$MOCK_ROOT/$4.installed" ] && echo package:present; exit 0;;
  shell:am:instrument) echo "$*" >> "$MOCK_ROOT/instrument.log"; echo 'OK (1 test)'; exit 0;;
  shell:dumpsys:gfxinfo) echo 'Total frames rendered: 42'; exit 0;;
  shell:dumpsys:package) echo 'Package [hu.elizerpist.hajnal] versionCode=99'; exit 0;;
  exec-out:cat:*frame-profile.txt|exec-out:cat:*framestats.txt) printf 'HAJNAL_TARGET package=hu.elizerpist.hajnal pid=123\n** Graphics info for pid 123 [hu.elizerpist.hajnal] **\nTotal frames rendered: 42\n---PROFILEDATA---\nFlags,FrameTimelineVsyncId,IntendedVsync,Vsync,InputEventId\n0,123,456,456,-10,789,\n'; exit 0;;
  exec-out:cat:*-ui.xml) echo '<hierarchy rotation="0"/>'; exit 0;;
  exec-out:cat:*v6-valid-v17-water-*.txt) echo 'stable v17 board snapshot'; exit 0;;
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
            run = subprocess.run(['bash', str(script)], cwd=root, env=env,
                                 capture_output=True, text=True)
            self.assertEqual(0, run.returncode, run.stderr + run.stdout[-4000:])
            self.assertTrue((root / 'evidence/signed-upgrade-test.log').is_file())
            log = (root / 'evidence/signed-upgrade-test.log').read_text()
            calls = (root / 'instrument.log').read_text()
            for method in ('prepareValidV16Upgrade', 'verifyValidV16Upgrade', 'verifyValidV16RelaunchAndReset',
                           'captureV5NativeStatesAndHideCards', 'verifyV5HiddenCardsRelaunch', 'verifyV5ShownCardsRelaunch',
                           'prepareValidV17Upgrade', 'verifyValidV17Upgrade', 'verifyV6CastleSizesRewardsAndCamera',
                           'prepareV7Frontier', 'deployV7FrontierCastle', 'relocateV7FrontierCastle',
                           'verifyV7FrontierTap', 'verifyV7Stations', 'prepareValidV18Upgrade', 'verifyValidV18Upgrade'):
                self.assertIn(method, calls)
            for method in ('prepareV17Onboarding', 'finishV17UpgradePreparation',
                           'prepareV6CastleSize', 'clearV6CastleRewards', 'deployV6Lookout',
                           'relocateV6Lookout', 'deployV6Castle', 'relocateV6Castle'):
                self.assertIn(method, calls)
            commands = (root / 'adb.log').read_text().splitlines()
            db_steps = ('prepareValidV17Upgrade', 'clearV6CastleRewards',
                        'relocateV6Lookout', 'relocateV6Castle')
            for method in db_steps:
                matches = [i for i, command in enumerate(commands)
                           if f'StarterSmokeTest#{method} ' in command]
                self.assertEqual(1 if method == 'prepareValidV17Upgrade' else 3, len(matches))
                for i in matches:
                    self.assertEqual('shell am force-stop hu.elizerpist.hajnal', commands[i - 1])
            for size in (1, 2, 3):
                for method in ('prepareV6CastleSize', 'clearV6CastleRewards',
                               'deployV6Lookout', 'relocateV6Lookout', 'deployV6Castle',
                               'relocateV6Castle', 'verifyV6CastleSizesRewardsAndCamera'):
                    self.assertTrue((root / f'evidence/v6-castle-{size}-{method}.log').is_file())
                    self.assertTrue(any(f'StarterSmokeTest#{method} ' in command and
                                        f'castleSize {size}' in command for command in commands))
                for suffix in ('.txt', '-before.png', '-before-ui.xml', '-after.png', '-after-ui.xml'):
                    self.assertTrue((root / f'evidence/water-station-vampirkastely-size-{size}{suffix}').is_file())
            self.assertEqual((root / 'evidence/v6-valid-v17-water-before.txt').read_text(),
                             (root / 'evidence/v6-valid-v17-water-after.txt').read_text())
            self.assertEqual((root / 'evidence/v7-valid-v18-water-before.txt').read_bytes(),
                             (root / 'evidence/v7-valid-v18-water-after.txt').read_bytes())
            for state in ('frontier', 'leghajokikoto', 'viharkertesz', 'castle-cards',
                          'castle-tukor', 'castle-hajnal', 'castle-bastya', 'lookout-photo',
                          'weaver-picker', 'weaver-2d', 'weaver-3d'):
                self.assertTrue((root / f'evidence/picker-water-upgrade-v7-{state}.png').is_file())
                self.assertIn('<hierarchy', (root / f'evidence/picker-water-upgrade-v7-{state}-ui.xml').read_text())
            for state in ('castle-1x1-photo-second', 'castle-2x2-photo-second',
                          'castle-3x3-photo-second', 'castle-fullscreen-zoom', 'castle-after-reset'):
                self.assertTrue((root / f'evidence/picker-water-upgrade-v6-{state}.png').is_file())
                self.assertIn('<hierarchy', (root / f'evidence/picker-water-upgrade-v6-{state}-ui.xml').read_text())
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
                'sha256sum': '#!/bin/sh\nif [ -n "$MOCK_BAD_HASH" ]; then echo bad; elif echo "$1" | grep -q d50b06a4d368; then echo "4ad9ee79c1f4609d03f3a293e90553ce29b6bc1f4697cd613822b0e68aaa2887  $1"; elif echo "$1" | grep -q b4e34d40c295; then echo "e40093cca0db2c1eaa69f09df4425e8a044adc31ead56e3d020b58a9fbe2f506  $1"; elif echo "$1" | grep -q 23f7636b0619; then echo "11994a7c07f3fbce55ddc60da5e5b0b98189fbd56184e7b94b0b72c117e81e7d  $1"; elif echo "$1" | grep -q eccb54df2c4c; then echo "25099ace752befa85c1bd39e1622afe67a7fac3790e299309b0cdc36520ecbb1  $1"; else echo "d49c37cf20fc195b05a8300847e7b462d25757819531956a7f83bcd5877d82e0  $1"; fi\n',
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
