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
for stage in before-basic before-extended after-extended database-timeout; do
  for suffix in png xml db.txt; do
    remote="/sdcard/Android/data/hu.elizerpist.hajnal/files/v6-setup-$stage.$suffix"
    if adb shell test -f "$remote"; then
      adb exec-out cat "$remote" > "evidence/v6-baseline/setup-$stage.$suffix"
    fi
  done
done
if [[ "$setup_status" -ne 0 ]] || ! grep -Eq '^OK \(1 test\)' evidence/v6-baseline/setup.txt; then
  adb exec-out screencap -p > evidence/v6-baseline/setup-failed-live.png || true
  adb shell uiautomator dump /sdcard/v6-setup-failed-live.xml || true
  adb exec-out cat /sdcard/v6-setup-failed-live.xml > evidence/v6-baseline/setup-failed-live.xml || true
  adb logcat -d > evidence/v6-baseline/setup-failed-logcat.txt || true
  exit 1
fi
cat > evidence/v6-baseline/perfetto.cfg <<'CONFIG'
buffers: { size_kb: 131072 fill_policy: RING_BUFFER }
data_sources: { config { name: "linux.ftrace" ftrace_config { ftrace_events: "sched/sched_switch" atrace_categories: "gfx" atrace_categories: "view" atrace_categories: "input" atrace_categories: "wm" atrace_categories: "am" atrace_apps: "hu.elizerpist.hajnal" } } }
data_sources: { config { name: "android.surfaceflinger.frametimeline" } }
data_sources: { config { name: "android.input.inputevent" android_input_event_config { mode: TRACE_MODE_TRACE_ALL } } }
duration_ms: 100000
write_into_file: true
CONFIG
{
  if [[ ${V6_MATRIX_SMOKE:-0} == 1 ]]; then
    echo 'root compact 2d basic shown'
    echo 'root fullscreen 3d extended hidden'
  else
    for scene in empty root one three fifty; do echo "$scene compact 2d basic shown"; done
    for shell in compact fullscreen; do
      for perspective in 2d 3d; do
        for engine in basic extended; do
          for cards in shown hidden; do
            if [ "$shell-$perspective-$engine-$cards" = compact-2d-basic-shown ]; then continue; fi
            echo "root $shell $perspective $engine $cards"
          done
        done
      done
    done
  fi
} > evidence/v6-baseline/matrix.txt
completed=0
while read -r scene shell perspective engine cards <&3; do
  label="$scene-$shell-$perspective-$engine-$cards"
  adb shell am force-stop hu.elizerpist.hajnal
  if adb shell pidof hu.elizerpist.hajnal | tr -d '\r' | grep -q '[0-9]'; then
    echo "Application process still alive after force-stop; refusing fixture write" >&2
    exit 1
  fi
  adb logcat -c
  adb shell perfetto --background -c - --txt -o "/data/misc/perfetto-traces/v6-$label.perfetto-trace" < evidence/v6-baseline/perfetto.cfg > "evidence/v6-baseline/$label-perfetto-start.txt"
  adb shell screenrecord --time-limit 90 "/sdcard/v6-$label.mp4" > "evidence/v6-baseline/$label-screenrecord.txt" 2>&1 &
  record_pid=$!
  set +e
  adb shell am instrument -w -e matrix true -e scene "$scene" -e shell "$shell" -e perspective "$perspective" -e engine "$engine" -e cards "$cards" -e class 'hu.elizerpist.hajnal.V6BaselineTest#measure' hu.elizerpist.hajnal.test/androidx.test.runner.AndroidJUnitRunner | tee "evidence/v6-baseline/$label-instrument.txt"
  result=${PIPESTATUS[0]}
  set -e
  if ! grep -Eq '^OK \(1 test\)' "evidence/v6-baseline/$label-instrument.txt"; then
    adb exec-out screencap -p > "evidence/v6-baseline/$label-failed-live.png" || true
    adb shell uiautomator dump "/sdcard/v6-$label-failed-live.xml" || true
    adb exec-out cat "/sdcard/v6-$label-failed-live.xml" > "evidence/v6-baseline/$label-failed-live.xml" || true
  fi
  adb shell killall -2 screenrecord || true
  wait "$record_pid" || true
  adb shell pkill -INT perfetto || true
  sleep 2
  adb logcat -d -s 'V6Baseline:I' 'flutter:I' > "evidence/v6-baseline/$label-logcat.txt"
  adb exec-out cat "/sdcard/v6-$label.mp4" > "evidence/v6-baseline/$label.mp4" || true
  adb exec-out cat "/data/misc/perfetto-traces/v6-$label.perfetto-trace" > "evidence/v6-baseline/$label.perfetto-trace" || true
  for suffix in before.png before.xml before-fast.png after.png after.xml; do
    adb exec-out cat "/sdcard/Android/data/hu.elizerpist.hajnal/files/v6-$label-$suffix" > "evidence/v6-baseline/$label-$suffix" || true
  done
  test "$result" -eq 0
  grep -Eq '^OK \(1 test\)' "evidence/v6-baseline/$label-instrument.txt"
  completed=$((completed + 1))
done 3< evidence/v6-baseline/matrix.txt
expected=$(wc -l < evidence/v6-baseline/matrix.txt)
if [[ "$completed" -ne "$expected" ]]; then
  echo "Only $completed of $expected planned scenarios completed" >&2
  exit 1
fi
printf 'Completed %s of %s planned scenarios\n' "$completed" "$expected"
