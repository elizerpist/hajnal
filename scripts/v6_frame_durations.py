#!/usr/bin/env python3
"""Summarize bounded Flutter frame/raster trace slices, never input latency."""
import argparse
import csv
import hashlib
import io
import json
import math
import re
import subprocess
import tempfile
from pathlib import Path

SCENES = ('empty', 'root', 'one', 'three', 'fifty')
VARIANTS = ('baseline', 'preflight')
EVENT = re.compile(r'^\S+\s+\S+\s+(\d+)\s+\d+\s+I V6Baseline: (DOWN|UP) scene=(\w+) id=(\d+) ns=(\d+)', re.M)

def sha(path):
    h = hashlib.sha256()
    with path.open('rb') as f:
        for block in iter(lambda: f.read(1024 * 1024), b''): h.update(block)
    return h.hexdigest()

def percentile(values, p):
    values = sorted(values)
    return values[math.ceil(p * len(values)) - 1] / 1e6

assert percentile([1_000_000, 2_000_000, 3_000_000], 0.5) == 2
assert percentile([1_000_000, 2_000_000, 3_000_000], 0.95) == 3

def query(processor, trace, sql):
    with tempfile.NamedTemporaryFile(mode='w', suffix='.sql') as f:
        f.write(sql); f.flush()
        p = subprocess.run([processor, 'query', '--quiet', '-f', f.name, str(trace)],
                           check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    return list(csv.DictReader(io.StringIO(p.stdout)))

def main():
    p = argparse.ArgumentParser()
    p.add_argument('--root', required=True, type=Path)
    p.add_argument('--processor', required=True)
    p.add_argument('--manifest', required=True, type=Path)
    p.add_argument('--out', required=True, type=Path)
    args = p.parse_args()
    manifest = json.loads(args.manifest.read_text())
    for path, digest in manifest['files'].items():
        if sha(args.root / path) != digest: raise ValueError(f'Provenance hash mismatch: {path}')
    output = {'source': manifest['source'], 'method': {
        'window': 'First logged DOWN id=0 through last logged UP id=60 plus 350 ms; complete slices only.',
        'sampling': 'All Flutter Frame and GPURasterizer::Draw slices fully inside the window, not per-input samples.',
        'ui': 'Frame async wall duration contained by exactly one Animator::BeginFrame on app main thread.',
        'raster': 'GPURasterizer::Draw wall duration on target process raster thread.',
        'percentile': 'Nearest rank ceil(p*n), durations in milliseconds.',
        'limits': 'Profile emulator, video recording and tracing overhead; not CPU scheduled time, FrameTiming, accepted-input count or input-to-present latency. Candidate is a non-final snapshot with failed native migration.',
    }, 'scenes': {}}
    for variant in VARIANTS:
        output['scenes'][variant] = {}
        for scene in SCENES:
            folder = args.root / ('v6-paired-' + variant)
            log = (folder / f'{scene}-logcat.txt').read_text()
            events = [(int(pid), action, int(idx), int(ns)) for pid, action, label, idx, ns in EVENT.findall(log) if label == scene]
            if len(events) != 122 or len({e[0] for e in events}) != 1:
                raise ValueError(f'{variant}/{scene}: missing or mixed input log')
            if [(e[1], e[2]) for e in events] != [(action, i) for i in range(61) for action in ('DOWN', 'UP')]:
                raise ValueError(f'{variant}/{scene}: unexpected input sequence')
            times = [e[3] for e in events]
            if any(a >= b for a,b in zip(times,times[1:])): raise ValueError('Non-monotonic input log')
            pid = events[0][0]; start = times[0]; end = times[-1] + 350_000_000
            trace = folder / f'{scene}.perfetto-trace'
            sql = f'''SELECT 'ui' kind, f.ts, f.dur, (SELECT COUNT(*) FROM slice b JOIN thread_track tt ON tt.id=b.track_id JOIN thread th USING(utid) WHERE b.name='Animator::BeginFrame' AND b.dur>0 AND b.ts<=f.ts AND b.ts+b.dur>=f.ts+f.dur AND th.tid={pid}) owners FROM slice f WHERE f.name='Frame' AND f.dur>0 AND f.ts>={start} AND f.ts+f.dur<={end}
UNION ALL SELECT 'raster' kind, s.ts,s.dur,1 owners FROM slice s JOIN thread_track tt ON tt.id=s.track_id JOIN thread th USING(utid) JOIN process p USING(upid) WHERE s.name='GPURasterizer::Draw' AND th.name LIKE '%.raster' AND p.pid={pid} AND s.dur>0 AND s.ts>={start} AND s.ts+s.dur<={end} ORDER BY kind,ts;'''
            rows = query(args.processor, trace, sql)
            result = {'pid': pid, 'window_start_elapsed_ns': start, 'window_end_elapsed_ns': end}
            for kind in ('ui', 'raster'):
                selected = [r for r in rows if r['kind'] == kind]
                if not selected or any(int(r['owners']) != 1 for r in selected):
                    raise ValueError(f'{variant}/{scene}: {kind} missing or ambiguous ownership')
                values = [int(r['dur']) for r in selected]
                result[kind] = {'n': len(values), 'p50_ms': percentile(values,.50),
                                'p95_ms': percentile(values,.95), 'p99_ms': percentile(values,.99)}
            stats = query(args.processor, trace, "SELECT name,value FROM stats WHERE severity='data_loss' AND value>0;")
            if stats: raise ValueError(f'{variant}/{scene}: trace reports data loss: {stats}')
            clock = query(args.processor, trace, "SELECT COUNT(*) n,MAX(ABS(clock_value-ts)) max_offset_ns FROM clock_snapshot WHERE clock_name='BOOTTIME';")
            if not clock or int(clock[0]['n']) == 0 or int(clock[0]['max_offset_ns']) > 1000:
                raise ValueError(f'{variant}/{scene}: trace clock is not verified BOOTTIME')
            result['boottime_snapshot_count'] = int(clock[0]['n'])
            output['scenes'][variant][scene] = result
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(output, indent=2, ensure_ascii=False) + '\n')

if __name__ == '__main__': main()
