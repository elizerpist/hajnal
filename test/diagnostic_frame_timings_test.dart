import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/diagnostics/frame_timings.dart';
import 'package:hajnal/features/walkable_path/application/walk_diagnostics.dart';

FrameTiming frame({
  required int wallFinish,
  int build = 100,
  int finish = 400,
}) => FrameTiming(
  vsyncStart: build,
  buildStart: build,
  buildFinish: build + 100,
  rasterStart: build + 100,
  rasterFinish: finish,
  rasterFinishWallTime: wallFinish,
);

void main() {
  testWidgets(
    'opt-in fence filters build start rather than batch or raster end',
    (tester) async {
      final rows = <Map<String, Object?>>[];
      final recorder = DiagnosticFrameTimings(rows.add)
        ..start(notBeforeWallMicroseconds: 1000000);
      addTearDown(recorder.stop);
      tester.platformDispatcher.onReportTimings!([
        frame(wallFinish: 999900),
        frame(wallFinish: 1000100),
        frame(wallFinish: 1000300), // build starts exactly at the fence.
        frame(wallFinish: 1000500),
      ]);
      expect(rows, hasLength(2));
      expect(recorder.excludedBeforeStart, 2);
      expect(recorder.invalidWallAnchor, 0);
      expect(rows.first['clock'], 'engine_unaligned');
      expect(rows.first['operation'], 'unknown');
      expect(rows.first['buildStart_us'], 100);
      expect(rows.first['rasterFinish_us'], 400);
      expect(rows.first['build_us'], 100);
      expect(rows.first['raster_us'], 200);
    },
  );

  testWidgets(
    'missing and invalid anchors fail closed only in fenced capture',
    (tester) async {
      final rows = <Map<String, Object?>>[];
      final recorder = DiagnosticFrameTimings(rows.add)
        ..start(notBeforeWallMicroseconds: 1000000);
      addTearDown(recorder.stop);
      tester.platformDispatcher.onReportTimings!([
        frame(wallFinish: 0),
        frame(wallFinish: 10), // Derived build wall time is not valid.
        frame(wallFinish: 1000500, build: 100, finish: 50),
        frame(wallFinish: 1000500),
      ]);
      expect(rows, hasLength(1));
      expect(recorder.invalidWallAnchor, 3);
      expect(recorder.excludedBeforeStart, 0);
      recorder.stop();
      tester.platformDispatcher.onReportTimings?.call([frame(wallFinish: 0)]);
      expect(rows, hasLength(1));

      recorder.start(); // Legacy capture accepts even absent wall anchors.
      expect(recorder.invalidWallAnchor, 0);
      expect(recorder.excludedBeforeStart, 0);
      tester.platformDispatcher.onReportTimings!([frame(wallFinish: 0)]);
      expect(rows, hasLength(2));
      expect(rows.last['total_span_us'], 300);
    },
  );

  testWidgets(
    'new capture resets exclusions and rejects preceding capture tail',
    (tester) async {
      final rows = <Map<String, Object?>>[];
      final recorder = DiagnosticFrameTimings(rows.add)
        ..start(notBeforeWallMicroseconds: 1000000);
      addTearDown(recorder.stop);
      tester.platformDispatcher.onReportTimings!([frame(wallFinish: 999900)]);
      expect(recorder.excludedBeforeStart, 1);
      recorder.stop();
      recorder.start(notBeforeWallMicroseconds: 2000000);
      expect(recorder.excludedBeforeStart, 0);
      tester.platformDispatcher.onReportTimings!([
        frame(wallFinish: 1000500),
        frame(wallFinish: 2000500),
      ]);
      expect(rows, hasLength(1));
      expect(recorder.excludedBeforeStart, 1);
    },
  );

  testWidgets('walk rejects delayed panel frames including crossing raster', (
    tester,
  ) async {
    final diagnostics = WalkDiagnostics(() => {});
    addTearDown(diagnostics.dispose);
    final before = DateTime.now().microsecondsSinceEpoch;
    diagnostics.start('meleg séta', 60);
    final after = DateTime.now().microsecondsSinceEpoch;
    tester.platformDispatcher.onReportTimings!([
      frame(wallFinish: before - 1),
      // Raster finishes after capture opens, but its build began before it.
      frame(wallFinish: after + 1, build: 100, finish: after - before + 1000),
    ]);
    diagnostics.stop();
    expect(diagnostics.report(), contains('UI: n=0'));
    expect(diagnostics.report(), contains('Raster: n=0'));
    expect(diagnostics.report(), contains('Kezdés előtti timing kizárva: 2'));
    expect(diagnostics.report(), contains('Hibás/hiányzó wall anchor: 0'));
    expect(diagnostics.report(), contains('stop után még kézbesítetlen'));
    diagnostics.start('meleg séta', 60);
    tester.platformDispatcher.onReportTimings!([
      frame(wallFinish: DateTime.now().microsecondsSinceEpoch + 300),
      frame(wallFinish: 0),
    ]);
    diagnostics.stop();
    expect(diagnostics.report(), contains('UI: n=1, p50=0.10 ms, p95=0.10 ms'));
    expect(
      diagnostics.report(),
      contains('Raster: n=1, p50=0.20 ms, p95=0.20 ms'),
    );
    expect(diagnostics.report(), contains('Kezdés előtti timing kizárva: 0'));
    expect(diagnostics.report(), contains('Hibás/hiányzó wall anchor: 1'));
  });
}
