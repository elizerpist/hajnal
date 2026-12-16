#!/usr/bin/env bash
set -euo pipefail
base_out=evidence/napi-reflexio-v6/ime-native
mkdir -p "$base_out"
printf 'source_sha=%s\nime_status=not_run\ncollector_status=not_run\nprivacy_status=not_run\n' \
  "$GITHUB_SHA" > "$base_out/gates.txt"
rm -f "$base_out/trace.txt" "$base_out/p2-panic-trace.txt" \
  "$base_out/p2-practice-trace.txt" "$base_out/p2-panic-threebutton-trace.txt" \
  "$base_out/run.log" "$base_out/flutter-finished"
rm -rf "$base_out/gesture" "$base_out/threebutton" "$base_out/p2-g-native"
serial="${ANDROID_SERIAL:-emulator-5554}"
[ "$(timeout 15s adb -s "$serial" shell getprop ro.kernel.qemu | tr -d '\r')" = 1 ]
# This dedicated emulator has a hardware keyboard; explicitly allow the real soft IME.
timeout 15s adb -s "$serial" shell settings put secure show_ime_with_hard_keyboard 1
{
  timeout 15s adb -s "$serial" shell settings get secure show_ime_with_hard_keyboard
  timeout 15s adb -s "$serial" shell settings get secure default_input_method
  timeout 15s adb -s "$serial" shell settings get global animator_duration_scale
} > "$base_out/emulator-settings.txt"
collect_os_state() {
  timeout 15s adb -s "$serial" shell dumpsys input_method > "$1/input-method.txt" || true
  timeout 15s adb -s "$serial" shell dumpsys window windows > "$1/windows.txt" || true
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
  collect_os_state "$base_out"
}
trap cleanup EXIT

configure_navigation() {
  local mode="$1" destination="$2" overlay expected_mode pid pid_status=0
  case "$mode" in
    gesture)
      overlay=com.android.internal.systemui.navbar.gestural
      expected_mode=2
      ;;
    threebutton)
      overlay=com.android.internal.systemui.navbar.threebutton
      expected_mode=0
      ;;
    *) return 1 ;;
  esac
  # Changing SystemUI navigation under a live Flutter surface can interrupt
  # rendering. Configure the dedicated synthetic install before each launch.
  timeout 15s adb -s "$serial" shell am force-stop hu.elizerpist.hajnal || return 1
  pid=$(timeout 15s adb -s "$serial" shell pidof hu.elizerpist.hajnal) || pid_status=$?
  [ "$pid_status" -le 1 ] && [ -z "${pid//$'\r'/}" ] || return 1
  timeout 15s adb -s "$serial" shell cmd overlay enable-exclusive --category "$overlay" || return 1
  timeout 15s adb -s "$serial" shell cmd overlay list \
    | tr -d '\r' > "$destination/overlays-before-launch.txt" || return 1
  grep -Fxq "[x] $overlay" "$destination/overlays-before-launch.txt" || return 1
  # SystemUI updates this setting asynchronously after selecting the overlay.
  timeout 5s bash -o pipefail -c '
    while :; do
      if timeout 1s adb -s "$1" shell settings get secure navigation_mode \
          | tr -d "\r" > "$2"; then
        if grep -Fxq "$3" "$2"; then exit 0; fi
      fi
      sleep .1
    done
  ' bash "$serial" "$destination/navigation-mode-before-launch.txt" "$expected_mode" || return 1
}

run_navigation() {
  local mode="$1" out="$base_out/$1" ime_status=0 collector_status=0
  mkdir -p "$out"
  printf 'source_sha=%s\nime_status=not_run\ncollector_status=not_run\n' "$GITHUB_SHA" > "$out/gates.txt"
  configure_navigation "$mode" "$out" || return 1
  : > "$out/run.log"
# Keep the app foreground while taking OS-composited frames, before flutter
# test removes its synthetic debug install. No capture/privacy flags change.
python3 -u - "$out" "$serial" "$mode" <<'PY' > "$out/p2-collector.log" 2>&1 &
import json, re, subprocess, sys, time
from pathlib import Path

out, serial, configured_mode = Path(sys.argv[1]), sys.argv[2], sys.argv[3]
package = 'hu.elizerpist.hajnal'
frames = out / 'p2-g-native'
frames.mkdir(exist_ok=True)
seen = set()
navigation = configured_mode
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
        state = adb('shell', 'dumpsys', 'activity', 'activities', timeout=3)
        if re.search(r'mCurrentFocus=.*hu\.elizerpist\.hajnal/', state):
            return state
        time.sleep(.1)
    (frames / f'{name}-foreground-failure.txt').write_text(state)
    raise AssertionError('Synthetic app is not foreground')

def diagnostics(reason):
    destination = out / 'diagnostics'
    destination.mkdir(exist_ok=True)
    commands = {
        'pid.txt': ('shell', 'pidof', package),
        'windows.txt': ('shell', 'dumpsys', 'window', 'windows'),
        'activity.txt': ('shell', 'dumpsys', 'activity', 'activities'),
        'input-method.txt': ('shell', 'dumpsys', 'input_method'),
        'logcat.txt': ('logcat', '-d', '-t', '300', '-v', 'threadtime'),
        'system.png': ('exec-out', 'screencap', '-p'),
    }
    (destination / 'reason.txt').write_text(reason + '\n')
    for name, args in commands.items():
        try:
            data = adb(*args, binary=True, timeout=3)
            (destination / name).write_bytes(data)
        except Exception as error:
            (destination / (name + '.error')).write_text(str(error))


def check_watchdog(started, last_progress, now):
    if started and now - last_progress > 120:
        diagnostics('No native phase/log progress for 120 seconds')
        raise TimeoutError('Native phase watchdog expired')


deadline = time.monotonic() + 1800
position = 0
pending = ''
native_started = False
last_progress = time.monotonic()
while time.monotonic() < deadline:
    with (out / 'run.log').open() as stream:
        stream.seek(position)
        pending += stream.read()
        position = stream.tell()
    lines = pending.split('\n')
    pending = lines.pop()
    for line in lines:
        phase_marker = 'HAJNAL_P2_NATIVE_PHASE '
        if phase_marker in line:
            phase = json.loads(line.split(phase_marker, 1)[1])
            native_started = True
            (out / 'last-phase.json').write_text(json.dumps(phase) + '\n')
        if native_started and line.strip():
            last_progress = time.monotonic()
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
                assert request['mode'] == configured_mode, request
                overlay = overlays[configured_mode]
                # Only verify the mode selected before Flutter launched.
                enabled = adb('shell', 'cmd', 'overlay', 'list')
                foreground(name)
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
            diagnostics(f'{name}: {error}')
            raise
    if (out / 'flutter-finished').exists():
        break
    check_watchdog(native_started, last_progress, time.monotonic())
    time.sleep(.1)
else:
    raise TimeoutError('Bounded P2 native collector expired')
assert len(seen) > 2, 'No P2/G requests reached the native collector'
assert recording is None, 'Native recording was not finalized'
PY
collector_pid=$!
# GitHub's default reporter buffers print messages until each test completes.
# Expanded emits the live requests while the foreground test waits for ACKs.
export HAJNAL_NATIVE_OUT="$out"
timeout --signal=TERM --kill-after=15s 25m bash -o pipefail -c \
  'flutter test "$@" 2>&1 | tee "$HAJNAL_NATIVE_OUT/run.log"' \
  bash integration_test/reflection_v6_ime_test.dart -d "$serial" --no-pub \
  --reporter expanded --fail-fast --dart-define=HAJNAL_BUILD_SHA="$GITHUB_SHA" \
  --dart-define=HAJNAL_NATIVE_NAVIGATION="$mode" &
flutter_pid=$!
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
local owners=(panic)
if [ "$mode" = gesture ]; then
  owners+=(practice)
  awk '/^HAJNAL_V6_IME_SYNTHETIC_V1$/{capture=1} capture{print} /^HAJNAL_V6_IME_RESULT_PASS$/{exit}' "$out/run.log" > "$out/trace.txt"
  grep -Fxq 'HAJNAL_V6_IME_RESULT_PASS' "$out/trace.txt" || ime_status=1
else
  for state in open closed; do
    for surface in flutter system; do
      [ -s "$out/p2-g-native/panic-threebutton-mode-3-$state-$surface.png" ] || ime_status=1
    done
  done
fi
for owner in "${owners[@]}"; do
  awk -v owner="$owner" '/^HAJNAL_P2_G_IME_SYNTHETIC_V1 owner=/{capture=($0 == "HAJNAL_P2_G_IME_SYNTHETIC_V1 owner=" owner)} capture{print} $0 == "HAJNAL_P2_G_IME_RESULT_PASS owner=" owner{exit}' "$out/run.log" > "$out/p2-$owner-trace.txt"
  grep -Fxq "HAJNAL_P2_G_IME_RESULT_PASS owner=$owner" "$out/p2-$owner-trace.txt" || ime_status=1
done
[ "$collector_status" -eq 0 ] || ime_status=1
collect_os_state "$out"
printf 'source_sha=%s\nime_status=%s\ncollector_status=%s\n' \
  "$GITHUB_SHA" "$ime_status" "$collector_status" > "$out/gates.txt"
[ "$ime_status" -eq 0 ] && [ "$collector_status" -eq 0 ]
}

for navigation in gesture threebutton; do
  if ! run_navigation "$navigation"; then break; fi
done

# A successful profile cannot substitute for the other required navigation mode.
ime_status=0
collector_status=0
for navigation in gesture threebutton; do
  gates="$base_out/$navigation/gates.txt"
  grep -Fxq "source_sha=$GITHUB_SHA" "$gates" 2>/dev/null || ime_status=1
  grep -Fxq 'ime_status=0' "$gates" 2>/dev/null || ime_status=1
  grep -Fxq 'collector_status=0' "$gates" 2>/dev/null || collector_status=1
done
for trace in trace.txt p2-panic-trace.txt p2-practice-trace.txt; do
  if [ -f "$base_out/gesture/$trace" ]; then cp "$base_out/gesture/$trace" "$base_out/$trace"; fi
done
if [ -f "$base_out/threebutton/p2-panic-trace.txt" ]; then
  cp "$base_out/threebutton/p2-panic-trace.txt" "$base_out/p2-panic-threebutton-trace.txt"
fi
privacy_status=not_run
if [ "$ime_status" -eq 0 ] && [ "$collector_status" -eq 0 ]; then
  privacy_status=0
  (cd android && ./gradlew :app:assembleDebugAndroidTest --stacktrace) || privacy_status=$?
  if [ "$privacy_status" -eq 0 ]; then
    timeout 120s adb -s "$serial" install -r build/app/outputs/flutter-apk/app-debug.apk || privacy_status=$?
    timeout 120s adb -s "$serial" install -r "$(find build/app/outputs/apk/androidTest -name '*.apk' -print -quit)" || privacy_status=$?
  fi
  if [ "$privacy_status" -eq 0 ]; then
    bash scripts/reflection_v6_privacy_control.sh || privacy_status=$?
  fi
fi
printf 'source_sha=%s\nime_status=%s\ncollector_status=%s\nprivacy_status=%s\n' \
  "$GITHUB_SHA" "$ime_status" "$collector_status" "$privacy_status" > "$base_out/gates.txt"
[ "$ime_status" -eq 0 ] && [ "$collector_status" -eq 0 ] && [ "$privacy_status" = 0 ]
