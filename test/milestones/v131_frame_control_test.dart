import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/diagnostics/frame_timings.dart';

void main() {
  testWidgets(
    'bounded engine adapter exports totalSpan without input pairing',
    (tester) async {
      final rows = <Map<String, Object?>>[];
      final recorder = DiagnosticFrameTimings(rows.add)..start();
      final timing = FrameTiming(
        vsyncStart: 100,
        buildStart: 200,
        buildFinish: 500,
        rasterStart: 700,
        rasterFinish: 1100,
        rasterFinishWallTime: 99999,
        frameNumber: 7,
      );
      tester.platformDispatcher.onReportTimings!([timing]);
      expect(rows.single['build_us'], 300);
      expect(rows.single['raster_us'], 400);
      expect(rows.single['total_span_us'], 1000);
      expect(rows.single['operation'], 'unknown');
      expect(rows.single['clock'], 'engine_unaligned');
      recorder.stop();
      tester.platformDispatcher.onReportTimings?.call([timing]);
      expect(rows, hasLength(1));
    },
  );
}
