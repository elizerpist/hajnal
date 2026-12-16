"""Exercise the native harness transport with synthetic adb/Flutter processes."""

import ast
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import textwrap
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

def event(value):
    with (root / 'order.txt').open('a') as stream:
        stream.write(value + '\n')

if command == 'gradlew':
    event('privacy-build')
    sys.exit(0)
if command == 'flutter':
    assert args[args.index('--reporter') + 1] == 'expanded'
    assert '--fail-fast' in args
    mode = next(arg.split('=', 2)[2] for arg in args
                if arg.startswith('--dart-define=HAJNAL_NATIVE_NAVIGATION='))
    assert (root / 'navigation.txt').read_text() == mode
    assert int((root / 'navigation-reads.txt').read_text()) >= 2
    event('flutter-' + mode)
    (root / 'running').touch()
    print('HAJNAL_P2_NATIVE_PHASE ' + json.dumps({'owner': 'panic', 'phase': 'begin'}), flush=True)
    requests = [{'kind': 'navigation', 'name': 'panic-nav-' + mode, 'mode': mode}]
    requests += [{'kind': 'capture', 'name': 'panic-' + mode + '-stage-' + str(stage)}
                 for stage in range(1, 5)]
    if mode == 'gesture':
        requests.append({'kind': 'capture', 'name': 'practice-gesture-normal'})
    else:
        requests += [{'kind': 'capture', 'name': 'panic-threebutton-mode-3-' + state}
                     for state in ('open', 'closed')]
    for request in requests:
        owner = request['name'].split('-', 1)[0]
        prefix = '/data/user/0/hu.elizerpist.hajnal/files/hajnal-p2-native-' + owner + '-123/'
        request['ack'] = prefix + request['name'] + '.ack'
        if request['kind'] == 'capture':
            request['path'] = prefix + request['name'] + '.png'
        print('HAJNAL_P2_NATIVE_REQUEST ' + json.dumps(request), flush=True)
        ack = root / 'acks' / (request['name'] + '.ack')
        deadline = time.monotonic() + 10
        while not ack.exists() and time.monotonic() < deadline:
            time.sleep(.02)
        if not ack.exists():
            (root / 'ack-expired.txt').touch()
            sys.exit(2)
    if mode == 'gesture':
        print('HAJNAL_V6_IME_SYNTHETIC_V1', flush=True)
        print('HAJNAL_V6_IME_RESULT_PASS', flush=True)
    for owner in (('panic', 'practice') if mode == 'gesture' else ('panic',)):
        if mode == 'threebutton' and os.environ.get('NATIVE_TEST_OMIT_THREEBUTTON_PASS'):
            continue
        print('HAJNAL_P2_G_IME_SYNTHETIC_V1 owner=' + owner, flush=True)
        print('HAJNAL_P2_G_IME_RESULT_PASS owner=' + owner, flush=True)
    (root / 'running').unlink()
    sys.exit(0)

assert command == 'adb', command
if args[:1] == ['-s']:
    args = args[2:]
if args[:3] == ['shell', 'getprop', 'ro.kernel.qemu']:
    print('1')
elif args[:4] == ['shell', 'am', 'force-stop', 'hu.elizerpist.hajnal']:
    event('stop')
    (root / 'running').unlink(missing_ok=True)
elif args[:3] == ['shell', 'pidof', 'hu.elizerpist.hajnal']:
    sys.exit(1)
elif args[:4] == ['shell', 'cmd', 'overlay', 'enable-exclusive']:
    assert not (root / 'running').exists(), 'Navigation changed with Flutter running'
    mode = 'threebutton' if args[-1].endswith('threebutton') else 'gesture'
    (root / 'navigation.txt').write_text(mode)
    (root / 'navigation-reads.txt').write_text('0')
    event('enable-' + mode)
elif args[:4] == ['shell', 'cmd', 'overlay', 'list']:
    mode = (root / 'navigation.txt').read_text()
    overlay = 'threebutton' if mode == 'threebutton' else 'gestural'
    print('[x] com.android.internal.systemui.navbar.' + overlay + '\r')
elif args[:5] == ['shell', 'settings', 'get', 'secure', 'navigation_mode']:
    reads = int((root / 'navigation-reads.txt').read_text())
    (root / 'navigation-reads.txt').write_text(str(reads + 1))
    actual = '0' if (root / 'navigation.txt').read_text() == 'threebutton' else '2'
    print(('9' if reads == 0 else actual) + '\r')
elif args[:4] == ['shell', 'dumpsys', 'window', 'windows']:
    # Android 35 lists app windows here but omits the current-focus field.
    print('Window #0 Window{123 hu.elizerpist.hajnal/MainActivity}')
elif args[:4] == ['shell', 'dumpsys', 'activity', 'activities']:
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

    def test_threebutton_writing_has_real_open_and_closed_system_captures(self):
        source = (ROOT / 'integration_test/survival_v2_ime_test.dart').read_text()
        self.assertRegex(source, r"if \(step == 2 && navigation == 'threebutton'\) \{\s*"
                                r"await proof\.exerciseThreeButtonPair\(\);")
        self.assertIn("await capture('threebutton-mode-3-open');", source)
        self.assertIn("await capture('threebutton-mode-3-closed');", source)

    def test_native_watchdog_starts_after_phase_and_is_bounded(self):
        script = SCRIPT.read_text()
        collector = 'import json, re, subprocess, sys, time' + script.split(
            'import json, re, subprocess, sys, time', 1)[1].split('\nPY\n', 1)[0]
        tree = ast.parse(collector)
        watchdog = next(node for node in tree.body
                        if isinstance(node, ast.FunctionDef) and node.name == 'check_watchdog')
        reasons = []
        namespace = {'diagnostics': reasons.append}
        exec(compile(ast.Module(body=[watchdog], type_ignores=[]), str(SCRIPT), 'exec'), namespace)
        check = namespace['check_watchdog']
        check(False, 0, 10000)  # Compilation has not entered a native phase.
        check(True, 0, 120)
        self.assertEqual(reasons, [])
        with self.assertRaisesRegex(TimeoutError, 'Native phase watchdog expired'):
            check(True, 0, 121)
        self.assertEqual(reasons, ['No native phase/log progress for 120 seconds'])
        self.assertIn('check_watchdog(native_started, last_progress, time.monotonic())', collector)

    def run_harness(self, *, foreground, omit_threebutton_pass=False):
        with tempfile.TemporaryDirectory(prefix='hajnal-native-harness-') as name:
            root = Path(name)
            (root / 'scripts').mkdir()
            (root / 'acks').mkdir()
            (root / 'bin').mkdir()
            (root / 'android').mkdir()
            shutil.copyfile(SCRIPT, root / 'scripts' / SCRIPT.name)
            (root / 'scripts/reflection_v6_privacy_control.sh').write_text(
                'touch "$NATIVE_TEST_ROOT/privacy-ran"\n')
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
            for mode in ('gesture', 'threebutton'):
                stale = out / mode
                stale.mkdir()
                (stale / 'gates.txt').write_text('source_sha=stale\nime_status=0\ncollector_status=0\n')
            env = dict(os.environ, PATH=f'{root / "bin"}:{os.environ["PATH"]}',
                       GITHUB_SHA=SOURCE_SHA, NATIVE_TEST_ROOT=str(root),
                       NATIVE_TEST_FOREGROUND='yes' if foreground else 'no')
            if omit_threebutton_pass:
                env['NATIVE_TEST_OMIT_THREEBUTTON_PASS'] = 'yes'
            result = subprocess.run(['bash', 'scripts/' + SCRIPT.name], cwd=root,
                                    env=env, capture_output=True, text=True, timeout=35)
            gates = (out / 'gates.txt').read_text()
            collector = (out / 'gesture/p2-collector.log').read_text()
            self.assertIn('source_sha=' + SOURCE_SHA, gates)
            self.assertNotIn('stale', gates)
            self.assertFalse((frames / 'stale.png').exists())
            self.assertFalse((root / 'ack-expired.txt').exists(), result.stdout + result.stderr)
            order = (root / 'order.txt').read_text().splitlines()
            if foreground:
                self.assertEqual(order[:6], ['stop', 'enable-gesture', 'flutter-gesture',
                                             'stop', 'enable-threebutton', 'flutter-threebutton'])
                self.assertIn('collected practice-gesture-normal', collector)
                self.assertEqual((out / 'trace.txt').read_text(),
                                 'HAJNAL_V6_IME_SYNTHETIC_V1\nHAJNAL_V6_IME_RESULT_PASS\n')
                for mode in ('gesture', 'threebutton'):
                    profile_gates = (out / mode / 'gates.txt').read_text()
                    self.assertIn('source_sha=' + SOURCE_SHA, profile_gates)
                    self.assertIn('collector_status=0', profile_gates)
                for state in ('open', 'closed'):
                    for surface in ('flutter', 'system'):
                        self.assertTrue((out / 'threebutton/p2-g-native' /
                                         f'panic-threebutton-mode-3-{state}-{surface}.png').is_file())
                if omit_threebutton_pass:
                    self.assertNotEqual(result.returncode, 0)
                    self.assertIn('ime_status=1\ncollector_status=0\nprivacy_status=not_run', gates)
                    self.assertIn('ime_status=0', (out / 'gesture/gates.txt').read_text())
                    self.assertIn('ime_status=1', (out / 'threebutton/gates.txt').read_text())
                    self.assertFalse((root / 'privacy-ran').exists())
                else:
                    self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                    self.assertIn('ime_status=0\ncollector_status=0\nprivacy_status=0', gates)
                    self.assertIn('HAJNAL_P2_G_IME_RESULT_PASS owner=panic',
                                  (out / 'p2-panic-threebutton-trace.txt').read_text())
                    self.assertTrue((root / 'privacy-ran').exists())
            else:
                self.assertNotEqual(result.returncode, 0)
                self.assertIn('Synthetic app is not foreground', collector)
                self.assertNotIn('ime_status=0\n', gates)
                self.assertTrue((out / 'gesture/p2-g-native/panic-nav-gesture-foreground-failure.txt').exists())
                self.assertTrue((out / 'gesture/diagnostics/windows.txt').exists())
                self.assertFalse((root / 'acks/panic-nav-gesture.ack').exists())
                self.assertEqual(order, ['stop', 'enable-gesture', 'flutter-gesture'])
                self.assertFalse((out / 'threebutton').exists())

    def test_live_requests_are_acknowledged_and_old_evidence_is_cleared(self):
        self.run_harness(foreground=True)

    def test_foreground_failure_stops_the_waiting_flutter_process(self):
        self.run_harness(foreground=False)

    def test_gesture_pass_cannot_replace_missing_threebutton_pass(self):
        self.run_harness(foreground=True, omit_threebutton_pass=True)


if __name__ == '__main__':
    unittest.main()
