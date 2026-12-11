#!/usr/bin/env python3
"""Summarize synthetic same-board controls; never infer physical frame timing."""
import argparse
from collections import defaultdict
import json
import math
from pathlib import Path
from statistics import median


def distribution(values, unit="us"):
    ordered = sorted(value for value in values if isinstance(value, (int, float)))
    if not ordered:
        return {'n': 0, f'median_{unit}': None, f'p95_{unit}': None}
    return {'n': len(ordered), f'median_{unit}': median(ordered),
            f'p95_{unit}': ordered[math.ceil(.95 * len(ordered)) - 1]}


def summarize(rows):
    groups = defaultdict(list)
    for row in rows:
        key = {k: v for k, v in row.items()
               if k not in {'mode', 'repetition', 'report', 'counters', 'harnessElapsed_us'}}
        groups[json.dumps(key, sort_keys=True)].append(row)
    output = []
    for key, group in sorted(groups.items()):
        result = {'case': json.loads(key)}
        for mode in ('old', 'new'):
            samples = [row for row in group if row['mode'] == mode]
            metrics = defaultdict(list)
            losses = defaultdict(int)
            timing_bases = defaultdict(int)
            fallback_operations = 0
            fallback_reasons = defaultdict(int)
            mesh_phases = defaultdict(int)
            for row in samples:
                report = row['report']
                for field in ('dropped', 'operationDetailsDropped',
                              'operationSummariesDropped', 'lossesDropped',
                              'hudDropped', 'unpairedFramesDropped'):
                    losses[field] += report.get(field, 0)
                # Identified loss rows describe omitted events; do not add them
                # to the event counter a second time.
                losses['identifiedLossRows'] += len(report.get('losses', []))
                metrics['harness_elapsed'].append(row['harnessElapsed_us'])
                events = report.get('events', [])
                operations = report.get('operations', [])
                matching = events
                if operations:
                    operation = operations[-1]
                    for field in ('surface_us', 'paint_us', 'board_frame_us',
                                  'board_widget_build_us', 'queue_wait_us',
                                  'transaction_us', 'frame_wait_us',
                                  'route_to_image_us', 'close_to_map_usable_us'):
                        metrics[field].append(operation.get(field))
                    matching = [event for event in events if event.get('op') == operation['op']]
                    draw = [event.get('draw_us') for event in matching
                            if event.get('stage') == 'draw_submitted']
                    if draw and isinstance(draw[-1], int):
                        for stage, name in (('pointer_up', 'input_to_raw_draw'),
                                            ('begin', 'begin_to_raw_draw')):
                            start = next((e['us'] for e in matching
                                          if e.get('stage') == stage), None)
                            if start is not None:
                                metrics[name].append(draw[-1] - start)
                                timing_bases[stage] += 1
                    route = next((e['us'] for e in matching
                                  if e.get('stage') == 'route_start'), None)
                    if route is not None:
                        shell = next((e['us'] for e in matching
                                      if e.get('stage') in {'shell_ready', 'surface_ready'}), None)
                        if shell is not None:
                            metrics['route_to_shell'].append(shell - route)
                for name, value in row.get('counters', {}).items():
                    metrics['counter_' + name].append(value)
                stage_events = [e for e in matching
                                if e.get('stage') in {'retained_counts', 'paint_counts'}]
                reasons = [reason for e in stage_events
                           for reason in e.get('terrain_fallback_reasons', [])]
                fallback_operations += bool(reasons)
                for reason in reasons:
                    fallback_reasons[reason] += 1
                for event in stage_events:
                    if phase := event.get('shore_mesh_phase'):
                        mesh_phases[phase] += 1
                for name in ('created', 'terrain_touched_chunks', 'terrain_reused_chunks',
                             'terrain_touched_edges', 'terrain_reused_edges', 'terrain_prepare_us',
                             'terrain_rebuilt_components', 'terrain_fallback_us',
                             'shore_mesh_us', 'shore_submit_us', 'frame_prepare_us'):
                    values = [e.get(name) for e in stage_events]
                    values = [v for v in values if isinstance(v, (int, float))]
                    if values:
                        metrics[name].append(sum(values))
            result[mode] = {'operations': len(samples), 'losses': dict(losses),
                            'drawTimingBases': dict(timing_bases),
                            'terrainFallbackOperations': fallback_operations,
                            'terrainFallbackReasons': dict(fallback_reasons),
                            'shoreMeshPhases': dict(mesh_phases),
                            'metrics': {name: distribution(
                                values, 'count' if name.startswith('counter_') or name in {
                                    'created', 'terrain_touched_chunks', 'terrain_reused_chunks',
                                    'terrain_touched_edges', 'terrain_reused_edges',
                                    'terrain_rebuilt_components'} else 'us')
                                for name, values in sorted(metrics.items())}}
        output.append(result)
    return {'environment': 'Software/JIT/proot controls only; physical acceptance PENDING USER ONLY',
            'engine_pairing': 'unpaired; no causal GPU/UI claim',
            'groups': output}


def self_check():
    assert distribution([]) == {'n': 0, 'median_us': None, 'p95_us': None}
    assert distribution([1, 2, 3, 4, None]) == {'n': 4, 'median_us': 2.5, 'p95_us': 4}
    assert distribution(list(range(1, 11)))['p95_us'] == 10
    row = {'mode': 'old', 'action': 'pan', 'repetition': 0,
           'harnessElapsed_us': 900, 'counters': {'worldBuilds': 0},
           'report': {'dropped': 0, 'events': [
               {'op': 1, 'stage': 'begin', 'us': 110},
               {'op': 1, 'stage': 'pointer_up', 'us': 100},
               {'op': 1, 'stage': 'draw_submitted', 'us': 900, 'draw_us': 200}],
               'operations': [{'op': 1}]}}
    group = summarize([row])['groups'][0]
    assert group['old']['metrics']['input_to_raw_draw']['median_us'] == 100
    assert group['old']['metrics']['begin_to_raw_draw']['median_us'] == 90
    row['report']['events'] = [event for event in row['report']['events']
                               if event['stage'] != 'pointer_up']
    handler = summarize([row])['groups'][0]['old']
    assert 'input_to_raw_draw' not in handler['metrics']
    assert handler['drawTimingBases'] == {'begin': 1}
    row['report'].update(dropped=2, operationSummariesDropped=1,
                         lossesDropped=1, unpairedFramesDropped=3,
                         losses=[{'reason': 'event cap'}, {'reason': 'event cap'}])
    losses = summarize([row])['groups'][0]['old']['losses']
    assert losses['dropped'] == 2 and losses['identifiedLossRows'] == 2
    assert losses['operationSummariesDropped'] == 1
    assert losses['lossesDropped'] == 1 and losses['unpairedFramesDropped'] == 3
    assert group['new']['operations'] == 0
    assert group['old']['metrics']['counter_worldBuilds'] == {
        'n': 1, 'median_count': 0, 'p95_count': 0}
    row['report']['events'] += [
        {'op': 99, 'stage': 'retained_counts', 'created': 88},
        {'op': 1, 'stage': 'retained_counts', 'created': 2,
         'terrain_fallback_reasons': ['ambiguous junction'], 'terrain_fallback_us': 70},
        {'op': 1, 'stage': 'paint_counts', 'shore_mesh_phase': 'before_paint'}]
    prepared = summarize([row])['groups'][0]['old']
    assert prepared['metrics']['created']['median_count'] == 2
    assert prepared['terrainFallbackOperations'] == 1
    assert prepared['terrainFallbackReasons'] == {'ambiguous junction': 1}
    assert prepared['shoreMeshPhases'] == {'before_paint': 1}


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('inputs', nargs='*', type=Path)
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    self_check()
    if args.inputs:
        rows = [row for path in args.inputs for row in json.loads(path.read_text())['rows']]
        text = json.dumps(summarize(rows), indent=2, ensure_ascii=False) + '\n'
        if args.output:
            args.output.write_text(text)
        else:
            print(text, end='')
