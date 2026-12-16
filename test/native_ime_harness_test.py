"""Exercise the native harness transport with synthetic adb/Flutter processes."""

import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import textwrap
import time
import unittest


ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / 'scripts/reflection_v6_native_control.sh'
SOURCE_SHA = '1' * 40
FAKE_COMMAND = r'''
import json, os, sys, time
from pathlib import Path

root = Path(os.environ['NATIVE_TEST_ROOT'])
args = sys.argv[1:]
command = Path(sys.argv[0]).name
if command == 'gradlew':
    sys.exit(0)
if command == 'flutter':
    assert args[args.index('--reporter') + 1] == 'expanded'
    assert '--fail-fast' in args
    requests = [
        {'kind': 'navigation', 'name': 'panic-nav-gesture', 'mode': 'gesture'},
        {'kind': 'capture', 'name': 'panic-gesture-stage-1'},
        {'kind': 'capture', 'name': 'practice-gesture-normal'},
    ]
    for request in requests:
        prefix = '/data/user/0/hu.elizerpist.hajnal/files/hajnal-p2-native-panic-123/'
        request['ack'] = prefix + request['name'] + '.ack'
        if request['kind'] == 'capture':
            request['path'] = prefix + request['name'] + '.png'
        print('HAJNAL_P2_NATIVE_REQUEST ' + json.dumps(request), flush=True)
        ack = root / 'acks' / (request['name'] + '.ack')
        deadline = time.monotonic() + 10
        while not ack.exists() and time.monotonic() < deadline:
            time.sleep(.02)
        if not ack.exists():
            sys.exit(2)
    print('HAJNAL_V6_IME_SYNTHETIC_V1', flush=True)
    print('HAJNAL_V6_IME_RESULT_PASS', flush=True)
    for owner in ('panic', 'practice'):
        print('HAJNAL_P2_G_IME_SYNTHETIC_V1 owner=' + owner, flush=True)
        print('HAJNAL_P2_G_IME_RESULT_PASS owner=' + owner, flush=True)
    sys.exit(0)

assert command == 'adb', command
if args[:1] == ['-s']:
    args = args[2:]
if args[:3] == ['shell', 'getprop', 'ro.kernel.qemu']:
    print('1')
elif args[:4] == ['shell', 'cmd', 'overlay', 'list']:
    print('[x] com.android.internal.systemui.navbar.gestural')
elif args[:4] == ['shell', 'dumpsys', 'window', 'windows']:
    package = 'hu.elizerpist.hajnal' if os.environ['NATIVE_TEST_FOREGROUND'] == 'yes' else 'launcher'
    print('mCurrentFocus=Window{123 ' + package + '/MainActivity}')
elif args[:3] == ['shell', 'wm', 'size']:
    print('Physical size: 320x640')
elif args[:1] == ['exec-out']:
    sys.stdout.buffer.write(b'\x89PNG\r\n\x1a\nsynthetic-frame')
elif args[:2] == ['shell', 'run-as'] and args[-2] == 'touch':
    (root / 'acks' / Path(args[-1]).name).touch()
'''


class NativeImeHarnessTest(unittest.TestCase):
    def test_native_requested_frames_are_enabled_before_registering_tests(self):
        source = (ROOT / 'integration_test/reflection_v6_ime_test.dart').read_text()
        initialization = 'final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();'
        policy = 'binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;'
        self.assertIn(initialization, source)
        self.assertIn(policy, source)
        self.assertEqual(source.count('framePolicy ='), 1)
        self.assertLess(source.index(initialization), source.index(policy))
        self.assertLess(source.index(policy), source.index('testWidgets('))

    def run_harness(self, *, foreground):
        with tempfile.TemporaryDirectory(prefix='hajnal-native-harness-') as name:
            root = Path(name)
            (root / 'scripts').mkdir()
            (root / 'acks').mkdir()
            (root / 'bin').mkdir()
            (root / 'android').mkdir()
            shutil.copyfile(SCRIPT, root / 'scripts' / SCRIPT.name)
            (root / 'scripts/reflection_v6_privacy_control.sh').write_text('exit 0\n')
            apk = root / 'build/app/outputs/apk/androidTest/test.apk'
            apk.parent.mkdir(parents=True)
            apk.write_bytes(b'synthetic')
            for path in (root / 'bin/adb', root / 'bin/flutter', root / 'android/gradlew'):
                path.write_text(f'#!{sys.executable}\n' + textwrap.dedent(FAKE_COMMAND))
                path.chmod(0o700)
            out = root / 'evidence/napi-reflexio-v6/ime-native'
            out.mkdir(parents=True)
            (out / 'gates.txt').write_text('stale gates\n')
            (out / 'trace.txt').write_text('stale trace\n')
            frames = out / 'p2-g-native'
            frames.mkdir()
            (frames / 'stale.png').write_bytes(b'stale')
            env = dict(os.environ, PATH=f'{root / "bin"}:{os.environ["PATH"]}',
                       GITHUB_SHA=SOURCE_SHA, NATIVE_TEST_ROOT=str(root),
                       NATIVE_TEST_FOREGROUND='yes' if foreground else 'no')
            start = time.monotonic()
            result = subprocess.run(['bash', 'scripts/' + SCRIPT.name], cwd=root,
                                    env=env, capture_output=True, text=True, timeout=18)
            elapsed = time.monotonic() - start
            gates = (out / 'gates.txt').read_text()
            collector = (out / 'p2-collector.log').read_text()
            self.assertIn('source_sha=' + SOURCE_SHA, gates)
            self.assertNotIn('stale', gates)
            self.assertFalse((frames / 'stale.png').exists())
            if foreground:
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                self.assertIn('ime_status=0\ncollector_status=0\nprivacy_status=0', gates)
                self.assertIn('collected practice-gesture-normal', collector)
                self.assertEqual((out / 'trace.txt').read_text(),
                                 'HAJNAL_V6_IME_SYNTHETIC_V1\nHAJNAL_V6_IME_RESULT_PASS\n')
            else:
                self.assertNotEqual(result.returncode, 0)
                self.assertIn('Synthetic app is not foreground', collector)
                self.assertNotIn('ime_status=0\n', gates)
                self.assertTrue((frames / 'panic-gesture-stage-1-foreground-failure.txt').exists())
                self.assertFalse((root / 'acks/panic-gesture-stage-1.ack').exists())
                # The collector fails after its five-second foreground bound;
                # supervision must stop Flutter before its own ten-second wait.
                self.assertLess(elapsed, 9)

    def test_live_requests_are_acknowledged_and_old_evidence_is_cleared(self):
        self.run_harness(foreground=True)

    def test_foreground_failure_stops_the_waiting_flutter_process(self):
        self.run_harness(foreground=False)


if __name__ == '__main__':
    unittest.main()
