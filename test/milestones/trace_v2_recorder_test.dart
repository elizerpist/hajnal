import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/board_diagnostics.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'water_page_test.dart' show MemoryBoard;

void main() {
  test('manual trace accepts board and photo actions from an empty window', () {
    final trace = BoardDiagnostics();
    addTearDown(trace.dispose);
    trace.startLagCapture({});
    for (final action in [
      'board_select',
      'photo_open',
      'photo_close',
      'scroll',
    ]) {
      expect(trace.tracesAction(action), isTrue, reason: action);
    }
  });

  test(
    'first semantic camera handler does not need a prior pointer operation',
    () async {
      final trace = BoardDiagnostics();
      final controller = WaterController(MemoryBoard(), diagnostics: trace);
      await controller.refresh();
      trace.startLagCapture({});
      controller.move(1, 0);
      expect(
        trace.capture.any(
          (row) => row['action'] == 'pan' && row['stage'] == 'begin',
        ),
        isTrue,
      );
      trace.stop();
      trace.startLagCapture({});
      controller.zoomIn();
      expect(
        trace.capture.any(
          (row) => row['action'] == 'zoom' && row['stage'] == 'begin',
        ),
        isTrue,
      );
      await controller.close();
      controller.dispose();
      trace.dispose();
    },
  );

  test('old capture engine callback cannot enter the new manual window', () {
    final trace = BoardDiagnostics();
    addTearDown(trace.dispose);
    trace.startLagCapture({});
    final old = trace.captureId;
    trace.accept('pan');
    trace.stop();
    trace.startLagCapture({});
    trace.accept('zoom');
    trace.event(
      'frame',
      'timing_unpaired',
      captureToken: old,
      data: {'frameNumber': 42, 'build_us': 500, 'raster_us': 100},
    );
    expect(jsonDecode(trace.report)['unpairedFrames'], isEmpty);
  });
  test(
    'copy selects only current/frozen manual snapshot and is bounded with loss identities',
    () async {
      final trace = BoardDiagnostics();
      addTearDown(trace.dispose);
      trace.startPlacementTrace({'appSha': 'automatic'});
      expect(
        await trace.exportReport(manualOnly: true),
        contains('Nincs kézi felvétel'),
      );
      trace.startLagCapture({'appSha': 'manual', 'vsyncBudget_us': 10000});
      final op = trace.accept('pan');
      trace.event(
        'camera',
        'applied',
        op: op,
        data: {'worldRevision': 1, 'cameraRevision': 1, 'editRevision': 0},
      );
      trace.event(
        'frame',
        'timing_unpaired',
        data: {'frameNumber': 7, 'build_us': 12000, 'raster_us': 2000},
      );
      trace.event('renderer', 'draw_submitted', op: op);
      final count = trace.capture.length;
      trace.event('paint', 'world_boundary', op: op);
      expect(
        trace.capture.length,
        count,
        reason: 'completed operations stay silent on idle repaint',
      );
      trace.stop();
      final frozen = await trace.exportReport(manualOnly: true);
      expect(frozen, contains('FROZEN'));
      expect(frozen, contains('Léptetés'));
      expect(frozen, contains('"overBudget":1'));
      trace.environment = {'theme': 'changed after freeze'};
      expect(await trace.exportReport(manualOnly: true), frozen);
      trace.startPlacementTrace({'appSha': 'later automatic'});
      expect(await trace.exportReport(manualOnly: true), frozen);
      trace.startLagCapture({'appSha': 'new manual'});
      expect(
        await trace.exportReport(manualOnly: true),
        isNot(contains('"action":"pan"')),
      );
      final current = trace.accept('zoom');
      for (var n = 0; n < 5000; n++) {
        trace.event(
          'test',
          'detail',
          op: current,
          data: {'n': n, 'payload': List.filled(100, 'x').join()},
        );
      }
      trace.stop();
      final full = await trace.exportReport(manualOnly: true);
      expect(utf8.encode(full).length, lessThanOrEqualTo(256 * 1024));
      expect(full, contains('event_capacity'));
      expect(full, contains('omitted_ranges='));
      expect(full, contains('"stage":"detail"'));
      expect(
        trace.capture.length,
        lessThanOrEqualTo(BoardDiagnostics.capacity),
      );
    },
  );

  testWidgets(
    'manual expiry freezes an empty idle capture and superseded camera stays explicit',
    (tester) async {
      final trace = BoardDiagnostics();
      addTearDown(trace.dispose);
      trace.startLagCapture({});
      await tester.pump(const Duration(seconds: 21));
      expect(trace.manualRecording, isFalse);
      expect(trace.capture, isEmpty);
      trace.startLagCapture({});
      final first = trace.accept('pan');
      final second = trace.accept('zoom');
      expect(
        trace.capture.any(
          (r) => r['op'] == first && r['stage'] == 'superseded',
        ),
        isTrue,
      );
      trace.event(
        'camera',
        'applied',
        op: second,
        data: {'worldRevision': 0, 'cameraRevision': 1, 'editRevision': 0},
      );
      trace.submittedFrame(
        worldRevision: 0,
        cameraRevision: 1,
        editRevision: 0,
        roads: 0,
        stations: 0,
        draws: [],
      );
      expect(
        trace.capture.any(
          (r) => r['op'] == second && r['stage'] == 'empty_board',
        ),
        isTrue,
      );
      trace.stop();
    },
  );
  test(
    'many distinct operations cannot overflow the export loss manifest',
    () async {
      final trace = BoardDiagnostics();
      addTearDown(trace.dispose);
      trace.startLagCapture({});
      for (var n = 0; n < 3000; n++) {
        final op = trace.accept('photo_open');
        trace.event(
          'test',
          'payload',
          op: op,
          data: {'data': List.filled(200, 'x').join()},
        );
        trace.event('photo', 'image_error', op: op);
      }
      trace.stop();
      final output = await trace.exportReport(manualOnly: true);
      expect(utf8.encode(output).length, lessThanOrEqualTo(256 * 1024));
      expect(output, contains('older_omitted_range='));
      expect(output, contains('operation_capacity'));
    },
  );

  test(
    'terminal cancellation and timeout override earlier published state in summary',
    () {
      final trace = BoardDiagnostics();
      addTearDown(trace.dispose);
      trace.startLagCapture({});
      final first = trace.accept('place');
      trace.event(
        'controller',
        'published',
        op: first,
        data: {'result': 'placed'},
      );
      trace.event('operation', 'timed_out', op: first);
      final second = trace.accept('pan');
      trace.event('camera', 'applied', op: second);
      trace.stop();
      final summaries = jsonDecode(trace.report)['operations'] as List;
      expect(summaries[0]['result'], 'timed_out');
      expect(summaries[1]['result'], 'cancelled');
    },
  );
  test(
    'late photo animation preserves the actual content terminal in both summaries',
    () {
      final trace = BoardDiagnostics();
      addTearDown(trace.dispose);
      trace.startLagCapture({});
      final op = trace.accept('photo_open');
      trace.event('photo', 'image_content_submit', op: op);
      trace.event('photo', 'image_presented', op: op);
      trace.event('photo', 'open_animation_end', op: op);
      expect(trace.operationLines.single, contains('kép rajza beadva'));
      final summary =
          (jsonDecode(trace.report)['operations'] as List).single as Map;
      expect(summary['terminal_stage'], 'image_content_submit');
    },
  );
}
