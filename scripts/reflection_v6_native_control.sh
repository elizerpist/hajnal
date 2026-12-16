#!/usr/bin/env bash
set -euo pipefail
out=evidence/napi-reflexio-v6/ime-native
mkdir -p "$out"
printf 'source_sha=%s\nime_status=not_run\ncollector_status=not_run\nprivacy_status=not_run\n' \
  "$GITHUB_SHA" > "$out/gates.txt"
: > "$out/run.log"
rm -f "$out/trace.txt" "$out/p2-panic-trace.txt" "$out/p2-practice-trace.txt" "$out/flutter-finished"
rm -rf "$out/p2-g-native"
serial="${ANDROID_SERIAL:-emulator-5554}"
[ "$(timeout 15s adb -s "$serial" shell getprop ro.kernel.qemu | tr -d '\r')" = 1 ]
# This dedicated emulator has a hardware keyboard; explicitly allow the real soft IME.
timeout 15s adb -s "$serial" shell settings put secure show_ime_with_hard_keyboard 1
{
  timeout 15s adb -s "$serial" shell settings get secure show_ime_with_hard_keyboard
  timeout 15s adb -s "$serial" shell settings get secure default_input_method
  timeout 15s adb -s "$serial" shell settings get global animator_duration_scale
} > "$out/emulator-settings.txt"
collect_os_state() {
  timeout 15s adb -s "$serial" shell dumpsys input_method > "$out/input-method.txt" || true
  timeout 15s adb -s "$serial" shell dumpsys window windows > "$out/windows.txt" || true
}
collector_pid=''
flutter_pid=''
cleanup() {
  if [ -n "$flutter_pid" ]; then
    kill "$flutter_pid" 2>/dev/null || true
    wait "$flutter_pid" 2>/dev/null || true
  fi
  if [ -n "$collector_pid" ]; then
    kill "$collector_pid" 2>/dev/null || true
    wait "$collector_pid" 2>/dev/null || true
  fi
  collect_os_state
}
trap cleanup EXIT
# Keep the app foreground while taking OS-composited frames, before flutter
# test removes its synthetic debug install. No capture/privacy flags change.
python3 -u - "$out" "$serial" <<'PY' > "$out/p2-collector.log" 2>&1 &
import json, re, subprocess, sys, time
from pathlib import Path

out, serial = Path(sys.argv[1]), sys.argv[2]
package = 'hu.elizerpist.hajnal'
frames = out / 'p2-g-native'
frames.mkdir(exist_ok=True)
seen = set()
navigation = None
recording = None
overlays = {
    'gesture': 'com.android.internal.systemui.navbar.gestural',
    'threebutton': 'com.android.internal.systemui.navbar.threebutton',
}

def adb(*args, binary=False, timeout=15):
    result = subprocess.run(['adb', '-s', serial, *args],
                            capture_output=True, timeout=timeout, check=True)
    return result.stdout if binary else result.stdout.decode().replace('\r', '')

def safe_path(path):
    assert re.fullmatch(r'/data/(?:user/0|data)/hu\.elizerpist\.hajnal/'
                        r'[A-Za-z0-9_./-]+/hajnal-p2-native-[a-z]+-\d+/'
                        r'[a-z0-9-]+\.(?:png|ack)', path), path
    assert '..' not in path.split('/'), path
    return path

def save_png(name, data):
    assert data.startswith(b'\x89PNG\r\n\x1a\n'), (name, data[:80])
    (frames / name).write_bytes(data)

def foreground(name):
    deadline = time.monotonic() + 5
    state = ''
    while time.monotonic() < deadline:
        state = adb('shell', 'dumpsys', 'window', 'windows', timeout=3)
        if re.search(r'mCurrentFocus=.*hu\.elizerpist\.hajnal/', state):
            return state
        time.sleep(.1)
    (frames / f'{name}-foreground-failure.txt').write_text(state)
    raise AssertionError('Synthetic app is not foreground')

deadline = time.monotonic() + 1800
position = 0
pending = ''
while time.monotonic() < deadline:
    with (out / 'run.log').open() as stream:
        stream.seek(position)
        pending += stream.read()
        position = stream.tell()
    lines = pending.split('\n')
    pending = lines.pop()
    for line in lines:
        marker = 'HAJNAL_P2_NATIVE_REQUEST '
        if marker not in line:
            continue
        request = json.loads(line.split(marker, 1)[1])
        name, kind = request['name'], request['kind']
        assert re.fullmatch('[a-z0-9-]+', name), name
        ack = safe_path(request['ack'])
        if ack in seen:
            continue
        seen.add(ack)
        try:
            if kind == 'navigation':
                navigation = request['mode']
                overlay = overlays[navigation]
                adb('shell', 'cmd', 'overlay', 'enable-exclusive', '--category', overlay)
                time.sleep(.5)
                enabled = adb('shell', 'cmd', 'overlay', 'list')
                assert re.search(r'\[x\]\s+' + re.escape(overlay) + r'\b', enabled), enabled
                (frames / f'{name}-overlays.txt').write_text(enabled)
                (frames / f'{name}-navigation-mode.txt').write_text(
                    adb('shell', 'settings', 'get', 'secure', 'navigation_mode'))
            elif kind == 'capture':
                path = safe_path(request['path'])
                request['foreground_before'] = foreground(name)
                save_png(f'{name}-flutter.png', adb('exec-out', 'run-as', package, 'cat', path, binary=True))
                save_png(f'{name}-system.png', adb('exec-out', 'screencap', '-p', binary=True))
                request['navigation_overlay'] = navigation
                request['wm_size'] = adb('shell', 'wm', 'size').strip()
                request['foreground'] = foreground(name)
                (frames / f'{name}.json').write_text(json.dumps(request, indent=2) + '\n')
            elif kind == 'record_start':
                assert recording is None, 'Only one bounded recording may run'
                foreground(name)
                owner = name.split('-', 1)[0]
                assert owner in ('panic', 'practice'), owner
                remote = f'/sdcard/hajnal-p2-native-{owner}.mp4'
                process = subprocess.Popen(['adb', '-s', serial, 'shell', 'screenrecord',
                                            '--time-limit', '120', '--bit-rate', '2000000', remote],
                                           stdout=subprocess.PIPE, stderr=subprocess.PIPE)
                time.sleep(.3)
                assert process.poll() is None, 'Native screenrecord did not start'
                pid = adb('shell', 'pidof', 'screenrecord').strip()
                assert re.fullmatch(r'\d+', pid), pid
                recording = (process, pid, remote, owner)
            elif kind == 'record_stop':
                assert recording is not None, 'No native recording to finish'
                process, pid, remote, owner = recording
                adb('shell', 'kill', '-2', pid)
                process.communicate(timeout=15)
                video = adb('exec-out', 'cat', remote, binary=True)
                assert len(video) > 32 and video[4:8] == b'ftyp', 'Native video is invalid'
                (frames / f'{owner}-ime-all-modes.mp4').write_bytes(video)
                recording = None
            else:
                raise AssertionError(f'Unknown native request: {kind}')
            adb('shell', 'run-as', package, 'touch', ack)
            print(f'collected {name}', flush=True)
        except Exception as error:
            print(f'HAJNAL_P2_NATIVE_COLLECTOR_ERROR {name}: {error}', flush=True)
            raise
    if (out / 'flutter-finished').exists():
        break
    time.sleep(.1)
else:
    raise TimeoutError('Bounded P2 native collector expired')
assert len(seen) > 2, 'No P2/G requests reached the native collector'
assert recording is None, 'Native recording was not finalized'
PY
collector_pid=$!
ime_status=0
# GitHub's default reporter buffers print messages until each test completes.
# Expanded emits the live requests while the foreground test waits for ACKs.
export HAJNAL_NATIVE_OUT="$out"
timeout --signal=TERM --kill-after=15s 25m bash -o pipefail -c \
  'flutter test "$@" 2>&1 | tee "$HAJNAL_NATIVE_OUT/run.log"' \
  bash integration_test/reflection_v6_ime_test.dart -d "$serial" --no-pub \
  --reporter expanded --fail-fast --dart-define=HAJNAL_BUILD_SHA="$GITHUB_SHA" &
flutter_pid=$!
collector_status=0
while kill -0 "$flutter_pid" 2>/dev/null; do
  if ! kill -0 "$collector_pid" 2>/dev/null; then
    wait "$collector_pid" || collector_status=$?
    collector_pid=''
    ime_status=1
    kill "$flutter_pid" 2>/dev/null || true
    break
  fi
  sleep .2
done
wait "$flutter_pid" || ime_status=$?
flutter_pid=''
touch "$out/flutter-finished"
if [ -n "$collector_pid" ]; then
  for attempt in $(seq 1 150); do
    if ! kill -0 "$collector_pid" 2>/dev/null; then break; fi
    sleep .2
  done
  if kill -0 "$collector_pid" 2>/dev/null; then
    kill "$collector_pid" 2>/dev/null || true
    collector_status=124
  fi
  wait "$collector_pid" || collector_status=$?
fi
collector_pid=''
awk '/^HAJNAL_V6_IME_SYNTHETIC_V1$/{capture=1} capture{print} /^HAJNAL_V6_IME_RESULT_PASS$/{exit}' "$out/run.log" > "$out/trace.txt"
grep -Fxq 'HAJNAL_V6_IME_RESULT_PASS' "$out/trace.txt" || ime_status=1
for owner in panic practice; do
  awk -v owner="$owner" '/^HAJNAL_P2_G_IME_SYNTHETIC_V1 owner=/{capture=($0 == "HAJNAL_P2_G_IME_SYNTHETIC_V1 owner=" owner)} capture{print} $0 == "HAJNAL_P2_G_IME_RESULT_PASS owner=" owner{exit}' "$out/run.log" > "$out/p2-$owner-trace.txt"
  grep -Fxq "HAJNAL_P2_G_IME_RESULT_PASS owner=$owner" "$out/p2-$owner-trace.txt" || ime_status=1
done
[ "$collector_status" -eq 0 ] || ime_status=1
collect_os_state
(cd android && ./gradlew :app:assembleDebugAndroidTest --stacktrace)
adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb install -r "$(find build/app/outputs/apk/androidTest -name '*.apk' -print -quit)"
privacy_status=0
bash scripts/reflection_v6_privacy_control.sh || privacy_status=$?
printf 'source_sha=%s\nime_status=%s\ncollector_status=%s\nprivacy_status=%s\n' \
  "$GITHUB_SHA" "$ime_status" "$collector_status" "$privacy_status" > "$out/gates.txt"
[ "$ime_status" -eq 0 ] && [ "$privacy_status" -eq 0 ]
