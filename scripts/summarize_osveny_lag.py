"""Summarize synthetic lag captures. Durations overlap; never add the columns."""
import json
import math
import statistics
import sys
from collections import defaultdict
from pathlib import Path


def metrics(sample):
    rows = sample['report']['events']

    def last(stage):
        return next((r for r in reversed(rows) if r['stage'] == stage), {})

    def interval(a, b):
        start, end = last(a).get('us'), last(b).get('us')
        return None if start is None or end is None else end - start

    applied = last('published') or last('applied')
    frame = next((r for r in rows if r['stage'] == 'frame_begin'
                  and r['us'] >= applied.get('us', math.inf)
                  and all(r.get(k) == applied.get(k)
                          for k in ('worldRevision', 'cameraRevision'))), {})
    start = last('pointer_up') or last('begin')
    draw = last('draw_submitted').get('draw_us')
    snapshot, board = last('frame_capture'), last('board_prepare')
    ready = last('asset_readiness').get('ready')
    return {
        'tap_draw_us': None if draw is None else draw - start['us'],
        'input_begin_us': interval('pointer_up', 'begin'),
        'next_frame_us': None if not frame else frame['us'] - applied['us'],
        'frame_board_gap_us': (board['us'] - board['duration_us'] - snapshot['us'])
        if board and snapshot else None,
        'visibility_us': snapshot.get('visibility_us'),
        'frame_prepare_us': snapshot.get('duration_us'),
        'scene_us': sum(r.get('duration_us', 0) for r in rows if r['stage'] == 'scene_prepare'),
        'persistent_us': last('persistent_prepare').get('duration_us'),
        'geometry_us': last('geometry_cache').get('duration_us'),
        'board_prepare_us': board.get('duration_us'),
        'retained_us': last('retained_counts').get('duration_us'),
        'asset_wait_us': sum(r.get('wait_us', 0) for r in rows if r['stage'] == 'ground_ready')
        if ready else None,
        'db_us': interval('transaction_begin', 'transaction_end'),
        'publish_notify_us': interval('published', 'notify_end'),
        'paint_us': last('paint_counts').get('paint_us'),
        'submit_callback_us': None if draw is None else last('draw_submitted')['us'] - draw,
    }


def distribution(values):
    values = sorted(v for v in values if v is not None)
    return {'n': len(values), 'median_us': statistics.median(values),
            'p95_us': values[math.ceil(.95 * len(values)) - 1]}


def summarize(path):
    data = json.loads(Path(path).read_text())
    groups = defaultdict(list)
    for sample in data['samples']:
        action = sample.get('action', 'same' if sample.get('sameCoverage') else 'changed')
        groups[(sample['roads'], sample['zoom'], action)].append(sample)
    result = []
    for (roads, zoom, action), samples in sorted(groups.items()):
        measured = [metrics(s) for s in samples]
        result.append({'roads': roads, 'zoom': zoom, 'action': action,
                       'n': len(samples),
                       'submitted': sum(any(e['stage'] == 'draw_submitted'
                                           for e in s['report']['events']) for s in samples),
                       'stages': {key: distribution([m[key] for m in measured])
                                  for key in measured[0]
                                  if any(m[key] is not None for m in measured)},
                       'cache': {stage: dict((str(hit), sum(e.get('hit') == hit
                                          for s in samples for e in s['report']['events']
                                          if e['stage'] == stage)) for hit in (True, False))
                                 for stage in ('scene_prepare', 'persistent_prepare', 'retained_counts')},
                       'unpaired_frames': sum(len(s['report'].get('unpairedFrames', [])) for s in samples)})
    return {'source': path, 'groups': result}


if __name__ == '__main__':
    if sys.argv[1:] == ['--self-test']:
        assert distribution([None, 1, 2, 3, 4]) == {'n': 4, 'median_us': 2.5, 'p95_us': 4}
        events = [{'stage': 'begin', 'us': 10},
                  {'stage': 'applied', 'us': 20, 'worldRevision': 1, 'cameraRevision': 2},
                  {'stage': 'frame_begin', 'us': 30, 'worldRevision': 1, 'cameraRevision': 1},
                  {'stage': 'frame_begin', 'us': 40, 'worldRevision': 1, 'cameraRevision': 2},
                  {'stage': 'draw_submitted', 'us': 100, 'draw_us': 70}]
        measured = metrics({'report': {'events': events}})
        assert measured['next_frame_us'] == 20
        assert measured['tap_draw_us'] == 60 and measured['submit_callback_us'] == 30
        print('summary self-check passed')
    else:
        print(json.dumps([summarize(path) for path in sys.argv[1:]], indent=2))
