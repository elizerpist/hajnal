#!/usr/bin/env bash
set -euo pipefail
mkdir -p evidence/v6-baseline
adb shell wm size 412x892
adb shell wm density 160
adb install -r "$RUNNER_TEMP/hajnal-v6-baseline-profile.apk"
adb install -r -t "$RUNNER_TEMP/hajnal-signed-test.apk"
{
  date -u '+%Y-%m-%dT%H:%M:%SZ'
  printf '%s\n' 'Production code and assets: 0258de7a4beb1be346721f43db6ac675c9d06a76'
  printf 'Test harness commit: '; git rev-parse HEAD
  sha256sum "$RUNNER_TEMP/hajnal-v6-baseline-profile.apk"
  adb shell getprop ro.product.model
  adb shell getprop ro.build.version.release
  adb shell getprop ro.hardware.egl
  adb shell getprop ro.hardware.vulkan
  adb shell dumpsys display
  adb shell dumpsys thermalservice
  adb shell dumpsys SurfaceFlinger | grep -m 5 -E 'GLES|RenderEngine|OpenGL' || true
} > evidence/v6-baseline/device.txt
adb logcat -c
set +e
adb shell am instrument -w -e class hu.elizerpist.hajnal.StarterSmokeTest#nativePickerPersistenceAndNavigation hu.elizerpist.hajnal.test/androidx.test.runner.AndroidJUnitRunner | tee evidence/v6-baseline/setup.txt
setup_status=${PIPESTATUS[0]}
set -e
if [[ "$setup_status" -ne 0 ]] || ! grep -Eq '^OK \(1 test\)' evidence/v6-baseline/setup.txt; then
  adb exec-out screencap -p > evidence/v6-baseline/setup-failed-live.png || true
  adb shell uiautomator dump /sdcard/v6-setup-failed-live.xml || true
  adb exec-out cat /sdcard/v6-setup-failed-live.xml > evidence/v6-baseline/setup-failed-live.xml || true
  adb logcat -d > evidence/v6-baseline/setup-failed-logcat.txt || true
  adb shell pidof hu.elizerpist.hajnal > evidence/v6-baseline/setup-failed-pid.txt || true
  exit 1
fi
cat > evidence/v6-baseline/perfetto.cfg <<'CONFIG'
buffers: { size_kb: 262144 fill_policy: RING_BUFFER }
data_sources: { config { name: "linux.ftrace" ftrace_config { ftrace_events: "sched/sched_switch" atrace_categories: "gfx" atrace_categories: "view" atrace_categories: "input" atrace_categories: "wm" atrace_categories: "am" atrace_apps: "hu.elizerpist.hajnal" } } }
data_sources: { config { name: "android.surfaceflinger.frametimeline" } }
data_sources: { config { name: "android.input.inputevent" android_input_event_config { mode: TRACE_MODE_TRACE_ALL } } }
data_sources: { config { name: "android.surfaceflinger.layers" surfaceflinger_layers_config { mode: MODE_ACTIVE trace_flags: TRACE_FLAG_COMPOSITION trace_flags: TRACE_FLAG_BUFFERS trace_flags: TRACE_FLAG_VIRTUAL_DISPLAYS } } }
data_sources: { config { name: "android.surfaceflinger.transactions" surfaceflinger_transactions_config { mode: MODE_ACTIVE } } }
duration_ms: 100000
write_into_file: true
flush_period_ms: 1000
CONFIG
for scene in ${V6_SCENES:-empty root one three fifty}; do
  adb shell am force-stop hu.elizerpist.hajnal
  if adb shell pidof hu.elizerpist.hajnal | tr -d '\r' | grep -q '[0-9]'; then
    echo "Application process still alive after force-stop; refusing fixture write" >&2
    exit 1
  fi
  adb logcat -c
  adb shell perfetto --background -c - --txt -o "/data/misc/perfetto-traces/v6-$scene.perfetto-trace" < evidence/v6-baseline/perfetto.cfg > "evidence/v6-baseline/$scene-perfetto-start.txt"
  adb shell screenrecord --time-limit 90 "/sdcard/v6-$scene.mp4" > "evidence/v6-baseline/$scene-screenrecord.txt" 2>&1 &
  record_pid=$!
  # Capture the SurfaceView latency ring repeatedly while the scene runs. A
  # final snapshot alone can lose earlier presents when the 128 slots wrap.
  latency_pid=''
  sentinel="evidence/v6-baseline/$scene-latency-running"
  if [[ ${V6_SURFACE_LATENCY:-0} == 1 ]]; then
    touch "$sentinel"
    (
    while test -e "$sentinel"; do
      printf '\nSAMPLE host_utc=%s\n' "$(date -u '+%Y-%m-%dT%H:%M:%S.%NZ')"
      adb shell cat /proc/uptime || true
      adb shell dumpsys SurfaceFlinger --list | tr -d '\r' > "evidence/v6-baseline/$scene-layers-current.txt"
      grep -F 'hu.elizerpist.hajnal/' "evidence/v6-baseline/$scene-layers-current.txt" | sed 's/^/LIST /' || true
      # Android 15 wraps debug names in RequestedLayerState{... parentId=...}.
      # --latency requires the exact layer name including #id, not the wrapper.
      sed -nE 's/^RequestedLayerState\{(.*#[0-9]+)([[:space:]].*)?\}$/\1/p' "evidence/v6-baseline/$scene-layers-current.txt" | grep -F 'SurfaceView[hu.elizerpist.hajnal/' | while IFS= read -r layer; do
        printf 'LAYER %s\n' "$layer"
        adb shell "dumpsys SurfaceFlinger --latency '$layer'" </dev/null || true
      done || true
      sleep 0.5
    done
    ) > "evidence/v6-baseline/$scene-surfaceflinger-latency.txt" 2>&1 &
    latency_pid=$!
  fi
  set +e
  adb shell am instrument -w -e scene "$scene" -e class 'hu.elizerpist.hajnal.V6BaselineTest#measure' hu.elizerpist.hajnal.test/androidx.test.runner.AndroidJUnitRunner | tee "evidence/v6-baseline/$scene-instrument.txt"
  result=${PIPESTATUS[0]}
  set -e
  if ! grep -Eq '^OK \(1 test\)' "evidence/v6-baseline/$scene-instrument.txt"; then
    # Preserve the live screen as well as the last attempted ready screenshot
    # if readiness fails, while the app process is still open.
    adb exec-out screencap -p > "evidence/v6-baseline/$scene-failed-live.png" || true
    adb shell uiautomator dump "/sdcard/v6-$scene-failed-live.xml" || true
    adb exec-out cat "/sdcard/v6-$scene-failed-live.xml" > "evidence/v6-baseline/$scene-failed-live.xml" || true
  fi
  if [[ -n "$latency_pid" ]]; then
    rm -f "$sentinel"
    wait "$latency_pid" || true
  fi
  adb shell killall -2 screenrecord || true
  wait "$record_pid" || true
  adb shell pkill -INT perfetto || true
  sleep 2
  adb logcat -d -s 'V6Baseline:I' 'flutter:I' > "evidence/v6-baseline/$scene-logcat.txt"
  adb exec-out cat "/sdcard/v6-$scene.mp4" > "evidence/v6-baseline/$scene.mp4" || true
  adb exec-out cat "/data/misc/perfetto-traces/v6-$scene.perfetto-trace" > "evidence/v6-baseline/$scene.perfetto-trace" || true
  for suffix in before.png before.xml after.png after.xml; do
    adb exec-out cat "/sdcard/Android/data/hu.elizerpist.hajnal/files/v6-$scene-$suffix" > "evidence/v6-baseline/$scene-$suffix" || true
  done
  test "$result" -eq 0
  grep -Eq '^OK \(1 test\)' "evidence/v6-baseline/$scene-instrument.txt"
done
