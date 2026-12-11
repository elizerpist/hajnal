#!/usr/bin/env python3
"""Synthetic preview/commit controls. Draw submission is not photon timing."""
import argparse
from collections import Counter
import json
from pathlib import Path
from summarize_render_refactor import distribution

LOSSES = ('dropped', 'operationDetailsDropped', 'operationSummariesDropped',
          'lossesDropped', 'hudDropped', 'unpairedFramesDropped')


def sample(row):
    report = row['report']
    assert all(report.get(k, 0) == 0 for k in LOSSES), 'lost capture'
    assert not report.get('losses'), 'identified loss'
    result = {'type': row['type'], 'i': row['i']}
    times = {}
    for action, prefix in [('select_target', 'select'), ('place', 'commit')]:
        operation = [o for o in report['operations'] if o['action'] == action]
        assert len(operation) == 1, (action, operation)
        op = operation[0]['op']
        events = [e for e in report['events'] if e.get('op') == op]
        inputs = [e['us'] for e in events if e['stage'] == 'pointer_up']
        draws = [e['draw_us'] for e in events if e['stage'] == 'draw_submitted'
                 and isinstance(e.get('draw_us'), int)]
        assert len(inputs) == len(draws) == 1, (action, inputs, draws)
        times[prefix] = (inputs[0], draws[0])
        retained = [e for e in events if e['stage'] == 'retained_counts']
        decisions = [d for e in retained for d in e.get('terrain_component_decisions', [])]
        assert all(e.get('terrain_component_decisions_omitted', 0) == 0 for e in retained), 'incomplete component decisions'
        result.update({
            prefix + '_input_draw_us': draws[0] - inputs[0],
            prefix + '_surface_us': sum(e.get('surface_us', 0) for e in retained),
            prefix + '_terrain_us': sum(e.get('terrain_prepare_us', 0) for e in retained),
            prefix + '_rebuilt_components': sum(e.get('terrain_rebuilt_components', 0) for e in retained),
            prefix + '_fallback_builds': sum(d.get('fallback_builds', 0) for d in decisions),
            prefix + '_fallback_us': sum(e.get('terrain_fallback_us', 0) for e in retained),
            prefix + '_decisions_omitted': sum(e.get('terrain_component_decisions_omitted', 0) for e in retained),
        })
    result['input_chain_span_us'] = times['commit'][1] - times['select'][0]
    result['active_input_draw_sum_us'] = sum(result[p + '_input_draw_us'] for p in ['select', 'commit'])
    result['chain_surface_us'] = sum(result[p + '_surface_us'] for p in ['select', 'commit'])
    result['promotion'] = [e.get('promotion') for e in row['commit_retained'] if 'promotion' in e]
    result['commit_reasons'] = [d for e in row['commit_retained'] for d in e.get('terrain_component_decisions', []) if d['action'] == 'rebuild']
    return result


def summarize(before, after):
    a = {(r['type'], r['i']): sample(r) for r in before}
    b = {(r['type'], r['i']): sample(r) for r in after}
    assert len(a) == len(before) and len(b) == len(after) and a.keys() == b.keys(), 'unpaired rows'
    groups = {}
    for kind in sorted({k[0] for k in a}):
        keys = [k for k in a if k[0] == kind]
        metrics = [k for k, v in a[keys[0]].items() if isinstance(v, int) and k != 'i']
        groups[kind] = {
            'paired_n': len(keys),
            'before': {m: distribution([a[k][m] for k in keys], 'us' if m.endswith('_us') else 'count') for m in metrics},
            'after': {m: distribution([b[k][m] for k in keys], 'us' if m.endswith('_us') else 'count') for m in metrics},
            'paired_delta_after_minus_before': {m: distribution([b[k][m]-a[k][m] for k in keys], 'us' if m.endswith('_us') else 'count') for m in metrics},
        }
    return {'units': 'us except explicitly named counts',
            'limits': 'software proot/JIT, not Android; input_chain_span includes controlled harness gap; active sum excludes gap; surface/terrain/fallback nested, never add them',
            'groups': groups, 'before_samples': list(a.values()), 'after_samples': list(b.values())}


def engine_window(report):
    """For a future private phone export; no per-operation engine pairing."""
    frames = report.get('unpairedFrames', [])
    budget = report.get('header', {}).get('vsyncBudget_us')
    streaks = []
    streak = 0
    known = 0
    for frame in frames:
        if not isinstance(frame.get('total_span_us'), (int, float)):
            if streak:
                streaks.append(streak)
                streak = 0
            continue
        known += 1
        if isinstance(budget, (int, float)) and frame.get('total_span_us', 0) > budget:
            streak += 1
        elif streak:
            streaks.append(streak)
            streak = 0
    if streak:
        streaks.append(streak)
    over = sum(streaks)
    return {'association': 'engine_unaligned, unpaired', 'n': len(frames),
            'build': distribution([f.get('build_us') for f in frames]),
            'raster': distribution([f.get('raster_us') for f in frames]),
            'total_span': distribution([f.get('total_span_us') for f in frames]),
            'vsyncBudget_us': budget, 'over_budget': over if budget else None,
            'total_span_known_n': known,
            'total_span_missing_n': len(frames) - known,
            'over_budget_ratio': over / known if known and budget else None,
            'streak_lengths': dict(Counter(streaks)) if budget else None,
            'longest_streak': max(streaks, default=0) if budget else None,
            'losses': {k: report.get(k, 0) for k in LOSSES}}


def self_check():
    assert distribution([1, 2, 3])['p95_us'] == 3
    r = engine_window({'header': {'vsyncBudget_us': 10}, 'unpairedFrames': [
        {'total_span_us': t, 'build_us': 1, 'raster_us': 2} for t in [11,12,5,20,7]]})
    assert r['over_budget'] == 3 and r['longest_streak'] == 2
    assert r['streak_lengths'] == {2: 1, 1: 1}
    assert engine_window({})['total_span']['n'] == 0
    assert engine_window({})['over_budget_ratio'] is None
    assert engine_window({'header': {'vsyncBudget_us': 10}, 'unpairedFrames': [{}]})['over_budget_ratio'] is None


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('inputs', nargs='*', type=Path)
    parser.add_argument('--phone', action='store_true')
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    self_check()
    if args.inputs:
        data = [json.loads(p.read_text()) for p in args.inputs]
        result = [engine_window(r) for r in data] if args.phone else summarize(*data)
        text = json.dumps(result, indent=2, ensure_ascii=False) + '\n'
        if args.output:
            args.output.write_text(text)
        else:
            print(text, end='')
