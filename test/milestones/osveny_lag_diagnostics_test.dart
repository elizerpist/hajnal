import 'dart:convert';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/board_diagnostics.dart';

void main() {
  test('manual lag window is silent idle and stops at 20 seconds', () {
    fakeAsync((clock) {
      final trace = BoardDiagnostics();
      var stopped = 0;
      trace.startLagCapture({'appSha': 'fixture'}, onStopped: () => stopped++);
      expect(trace.recording, isTrue);
      expect(trace.measuring, isFalse);
      expect(trace.capture, isEmpty);
      expect(trace.accept('select_type'), isNull);
      clock.elapse(const Duration(seconds: 19));
      expect(trace.capture, isEmpty);
      clock.elapse(const Duration(seconds: 1));
      expect(trace.recording, isFalse);
      expect(stopped, 1);
      final frozen = trace.shortReport;
      trace.event('test', 'late');
      expect(trace.shortReport, frozen);
      trace.dispose();
    });
  });
  test(
    'camera operation keeps its revision, stages, gaps and unpaired frames',
    () {
      final trace = BoardDiagnostics();
      addTearDown(trace.dispose);
      trace.startLagCapture({'appSha': 'fixture'});
      final op = trace.accept('pan');
      expect(trace.activeMeasurement, op);
      trace.event(
        'camera',
        'applied',
        op: op,
        data: {'worldRevision': 1, 'cameraRevision': 2, 'editRevision': 0},
      );
      trace.event('board', 'frame_begin', op: op);
      trace.event(
        'board',
        'scene_prepare',
        op: op,
        data: {'duration_us': 12, 'hit': true},
      );
      trace.event(
        'frame',
        'timing_unpaired',
        data: {'build_us': 100, 'raster_us': 200},
      );
      trace.event(
        'frame',
        'timing_unpaired',
        data: {'build_us': 300, 'raster_us': 400},
      );
      trace.submittedFrame(
        worldRevision: 1,
        cameraRevision: 2,
        editRevision: 0,
        roads: 8,
        stations: 4,
        draws: [
          {
            'cell': [3, 6],
            'kind': 'road',
            'asset': 'road.svg',
            'preview': false,
          },
        ],
      );
      expect(trace.activeMeasurement, isNull);
      trace.stop();
      expect(trace.shortReport, contains('Léptetés'));
      expect(trace.shortReport, contains('scene'));
      expect(trace.shortReport, contains('UI/raster unpaired'));
      expect(trace.shortReport, contains('UI n=2 median=200.0us p95=300us'));
      expect(trace.shortReport, contains('hiányzik='));
      expect(utf8.encode(trace.shortReport).length, lessThanOrEqualTo(8192));
    },
  );
  test('accepting a camera tap never supersedes its own pointer operation', () {
    final trace = BoardDiagnostics();
    addTearDown(trace.dispose);
    trace.startLagCapture({});
    final op = trace.pointerDown('pan', 1, Duration.zero, {});
    trace.pointerUp(1, Duration.zero);
    expect(trace.accept('pan'), op);
    expect(trace.activeMeasurement, op);
    expect(trace.capture.any((r) => r['stage'] == 'superseded'), isFalse);
  });
  test('manual window preserves stock and station acceptance witnesses', () {
    final trace = BoardDiagnostics();
    addTearDown(trace.dispose);
    trace.startLagCapture({});
    final stock = trace.accept('add_stock');
    expect(stock, isNotNull);
    trace.event(
      'controller',
      'stock_requested',
      op: stock,
      data: {'type': 'straight', 'before': 1},
    );
    trace.event('store', 'transaction_begin', op: stock);
    trace.event('store', 'transaction_end', op: stock);
    trace.event('store', 'stock_saved', op: stock);
    trace.event('store', 'load_end', op: stock, data: {'selectedStock': 2});
    expect(trace.shortReport, contains('straight: 1 → 2 · mentve'));
    expect(trace.shortReport, contains('tranzakció'));
    final station = trace.accept('deploy_station');
    expect(station, isNotNull);
    trace.event(
      'controller',
      'applied',
      op: station,
      data: {'worldRevision': 1, 'cameraRevision': 2, 'editRevision': 0},
    );
    trace.submittedFrame(
      worldRevision: 1,
      cameraRevision: 2,
      editRevision: 0,
      roads: 0,
      stations: 1,
      draws: [
        {
          'cell': [2, 7],
          'kind': 'station',
          'asset': 'lookout.svg',
          'preview': false,
        },
      ],
    );
    trace.stop();
    expect(trace.operationLines.last, contains('Állomás · rajz beadva'));
  });
  test(
    'submit time excludes callback delay and frame wait matches revisions',
    () {
      final trace = BoardDiagnostics();
      addTearDown(trace.dispose);
      trace.startLagCapture({});
      final op = trace.accept('pan');
      final begin =
          trace.capture.firstWhere((r) => r['stage'] == 'begin')['us'] as int;
      trace.event(
        'camera',
        'applied',
        op: op,
        data: {
          'us': begin + 100,
          'worldRevision': 1,
          'cameraRevision': 2,
          'editRevision': 0,
        },
      );
      for (final (offset, revision) in [(150, 1), (200, 2)]) {
        trace.event(
          'board',
          'frame_begin',
          op: op,
          data: {
            'us': begin + offset,
            'worldRevision': 1,
            'cameraRevision': revision,
          },
        );
      }
      trace.event(
        'renderer',
        'paint_counts',
        op: op,
        data: {
          'us': begin + 900,
          'draw_submit_us': begin + 400,
          'paint_us': 20,
          'worldRevision': 1,
          'cameraRevision': 2,
          'editRevision': 0,
        },
      );
      trace.submittedFrame(
        worldRevision: 1,
        cameraRevision: 2,
        editRevision: 0,
        roads: 8,
        stations: 4,
        draws: [
          {
            'cell': [3, 6],
            'kind': 'road',
            'asset': 'road.svg',
            'preview': false,
          },
        ],
      );
      trace.stop();
      expect(trace.shortReport, contains('tap→draw=400us'));
      expect(trace.shortReport, contains('next-frame=100us'));
    },
  );
  test('operation export sums preparations before a final cache hit', () {
    final trace = BoardDiagnostics();
    addTearDown(trace.dispose);
    trace.startLagCapture({});
    final op = trace.accept('deploy_station');
    for (final (duration, surface, created, hit) in [
      (100, 80, 25, false),
      (5, 2, 0, true),
    ]) {
      trace.event(
        'renderer',
        'retained_counts',
        op: op,
        data: {
          'duration_us': duration,
          'surface_us': surface,
          'surface_hit': hit,
          'hit': hit,
          'created': created,
          'retained': 25,
        },
      );
    }
    trace.stop();
    expect(trace.shortReport, contains('surface=82us hit/miss=1/1'));
    expect(
      trace.shortReport,
      contains('retained=105us hit/miss=1/1 +/keep=25/25'),
    );
    expect(trace.capture.any((r) => r['stage'] == 'draw_submitted'), isFalse);
  });
}
