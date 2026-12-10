import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/board_diagnostics.dart';

void main() {
  test('world paint is paired only with matching observed revisions', () {
    final trace = BoardDiagnostics();
    addTearDown(trace.dispose);
    trace.start({});
    final first = trace.accept('pan');
    trace.event(
      'camera',
      'applied',
      op: first,
      data: {'worldRevision': 1, 'cameraRevision': 1},
    );
    final second = trace.accept('pan');
    trace.event(
      'camera',
      'applied',
      op: second,
      data: {'worldRevision': 1, 'cameraRevision': 2},
    );
    trace.event(
      'paint',
      'world_boundary',
      data: {'worldRevision': 1, 'cameraRevision': 2},
    );
    trace.stop();
    final operations =
        (jsonDecode(trace.report) as Map<String, dynamic>)['operations']
            as List;
    expect(operations[0]['world_paint_pairing'], 'unknown_or_coalesced');
    expect(operations[1]['world_paint_pairing'], 'matching_boundary_revision');
  });
  test(
    'operations preserve pointer identity and a stopped capture is frozen',
    () {
      final trace = BoardDiagnostics();
      addTearDown(trace.dispose);
      trace.start({'appSha': 'test'});
      final a = trace.pointerDown(
        'pan',
        7,
        const Duration(microseconds: 1),
        {},
      );
      final b = trace.pointerDown(
        'zoom',
        8,
        const Duration(microseconds: 2),
        {},
      );
      trace.pointerUp(8, const Duration(microseconds: 3));
      expect(trace.accept('zoom'), b);
      trace.pointerUp(7, const Duration(microseconds: 4), cancelled: true);
      trace.mark();
      trace.stop();
      final frozen = trace.report;
      trace.event('db', 'late', op: a);
      expect(trace.report, frozen);
      trace.clearLive();
      expect(trace.report, frozen);
      trace.start({'appSha': 'new'});
      trace.event('db', 'late', op: b);
      expect(trace.capture.any((e) => e['stage'] == 'late'), isFalse);
      trace.stop();
    },
  );
  test('bounded capture counts evicted records', () {
    final trace = BoardDiagnostics();
    addTearDown(trace.dispose);
    trace.start({});
    for (var i = 0; i < BoardDiagnostics.capacity + 100; i++) {
      trace.event('test', 'record');
    }
    trace.stop();
    expect(trace.capture.length, BoardDiagnostics.capacity);
    expect(trace.dropped, greaterThan(0));
  });
  test('HUD floods do not evict completed operation summaries', () {
    final trace = BoardDiagnostics();
    addTearDown(trace.dispose);
    trace.start({});
    final op = trace.accept('place');
    trace.event(
      'controller',
      'published',
      op: op,
      data: {'worldRevision': 2, 'cameraRevision': 1, 'editRevision': 3},
    );
    trace.event(
      'paint',
      'world_boundary',
      data: {'worldRevision': 2, 'cameraRevision': 1, 'editRevision': 3},
    );
    for (var i = 0; i < BoardDiagnostics.capacity + 100; i++) {
      trace.event('paint', 'hud_boundary');
    }
    trace.stop();
    final report = jsonDecode(trace.report) as Map<String, dynamic>;
    final operations = report['operations'] as List;
    expect(operations.single['action'], 'place');
    expect(
      operations.single['world_paint_pairing'],
      'matching_boundary_revision',
    );
    expect(report['hudDropped'], greaterThan(0));
    expect(report['operationSummariesDropped'], 0);
  });
}
