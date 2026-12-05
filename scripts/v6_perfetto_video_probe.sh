#!/usr/bin/env bash
set -euo pipefail
out=evidence/v6-perfetto-video-probe
mkdir -p "$out"
adb shell wm size 412x892
adb shell wm density 160
adb shell getprop > "$out/getprop.txt"
adb shell perfetto --version > "$out/perfetto-version.txt" 2>&1 || true
adb shell perfetto --query --long > "$out/perfetto-query.txt" 2>&1 || true
adb shell cmd device_config list surfaceflinger > "$out/surfaceflinger-flags.txt" 2>&1 || true
adb shell getprop ro.build.fingerprint > "$out/build-fingerprint.txt"
adb shell setprop debug.tracing_video_allowed true > "$out/video-enable.txt" 2>&1 || true
adb shell perfetto --query --long > "$out/perfetto-query-after-enable.txt" 2>&1 || true
cat > "$out/probe.cfg" <<'CONFIG'
buffers: { size_kb: 131072 fill_policy: RING_BUFFER }
data_sources: { config { name: "linux.ftrace" ftrace_config { ftrace_events: "sched/sched_switch" atrace_categories: "gfx" atrace_categories: "input" atrace_categories: "view" atrace_apps: "hu.elizerpist.hajnal" } } }
data_sources: { config { name: "android.display.video" } }
data_sources: { config { name: "android.surfaceflinger.virtualdisplay" } }
data_sources: { config { name: "android.surfaceflinger.frametimeline" } }
data_sources: { config { name: "android.surfaceflinger.layers" surfaceflinger_layers_config { mode: MODE_ACTIVE trace_flags: TRACE_FLAG_COMPOSITION trace_flags: TRACE_FLAG_BUFFERS trace_flags: TRACE_FLAG_VIRTUAL_DISPLAYS } } }
data_sources: { config { name: "android.surfaceflinger.transactions" surfaceflinger_transactions_config { mode: MODE_ACTIVE } } }
data_sources: { config { name: "android.input.inputevent" android_input_event_config { mode: TRACE_MODE_TRACE_ALL } } }
duration_ms: 15000
CONFIG
adb shell perfetto -c - --txt -o /data/misc/perfetto-traces/v6-video-probe.pftrace < "$out/probe.cfg" > "$out/trace-start.txt" 2>&1 &
record_pid=$!
sleep 4
adb shell input keyevent KEYCODE_HOME
adb shell input swipe 350 350 100 350 300
adb shell input keyevent KEYCODE_APP_SWITCH
adb shell input keyevent KEYCODE_HOME
wait "$record_pid" || true
adb shell perfetto --query --long > "$out/perfetto-query-after-trace.txt" 2>&1 || true
adb exec-out cat /data/misc/perfetto-traces/v6-video-probe.pftrace > "$out/probe.pftrace" || true
if [[ ! -s "$out/probe.pftrace" ]]; then
  echo 'NO_TRACE: inspect trace-start and producer query' | tee "$out/status.txt"
  exit 0
fi
curl -fsSL https://get.perfetto.dev/trace_processor -o "$out/trace_processor"
chmod +x "$out/trace_processor"
"$out/trace_processor" --version > "$out/trace-processor-version.txt" 2>&1 || true
if ! "$out/trace_processor" query "$out/probe.pftrace" \
  'SELECT COUNT(*) AS video_frames, COUNT(frame_timeline_vsync_id) AS linked_frames FROM __intrinsic_video_frames' \
  > "$out/link-count.csv" 2> "$out/query-error.txt"; then
  echo 'NO_LINK_QUERY: trace processor or trace does not support video-frame linkage' | tee "$out/status.txt"
  exit 0
fi
"$out/trace_processor" query "$out/probe.pftrace" \
  "SELECT name, value FROM stats WHERE name IN ('android_video_vsync_composite_unmatched', 'android_video_vsync_present_time_ambiguous')" \
  > "$out/link-stats.csv" 2> "$out/stats-error.txt" || true
python3 - "$out/link-count.csv" "$out/status.txt" <<'PY'
import csv, sys
with open(sys.argv[1], newline='') as f:
    rows = list(csv.DictReader(f))
if len(rows) != 1:
    raise SystemExit('Unexpected trace processor CSV output')
frames, linked = (int(rows[0][name]) for name in ('video_frames', 'linked_frames'))
status = f'PROBE frames={frames} linked_frames={linked}'
print(status)
open(sys.argv[2], 'w').write(status + '\n')
PY
# Linked pixels are not, by themselves, a validated physical presentation or
# event-to-frame measurement. Save the raw trace for the subsequent audit.
