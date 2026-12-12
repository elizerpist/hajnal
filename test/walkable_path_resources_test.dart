import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/retained_picture.dart';
import 'package:hajnal/features/walkable_path/application/walk_tap_sequence.dart';
import 'package:hajnal/features/walkable_path/application/walk_assets.dart';
import 'package:hajnal/features/walkable_path/application/walk_controller.dart';
import 'package:hajnal/features/walkable_path/application/walk_diagnostics.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('diagnostic frame window is bounded and reports 120Hz overruns', (
    tester,
  ) async {
    final diagnostics = WalkDiagnostics(() => {});
    diagnostics.start('meleg séta', 120);
    final frame = ui.FrameTiming(
      vsyncStart: 0,
      buildStart: 0,
      buildFinish: 10000,
      rasterStart: 10000,
      rasterFinish: 30000,
      rasterFinishWallTime: 30000,
      frameNumber: 1,
    );
    tester.platformDispatcher.onReportTimings!(List.filled(4097, frame));
    diagnostics.stop();
    final report = diagnostics.report();
    expect(report, contains('UI: n=4096, p50=10.00 ms, p95=10.00 ms'));
    expect(report, contains('Raster: n=4096, p50=20.00 ms, p95=20.00 ms'));
    expect(report, contains('>8.33 ms: 4096/4096 (100.0%)'));
    expect(report, contains('egymás után max=4096'));
    expect(diagnostics.dropped, 1);
    diagnostics.dispose();
  });
  test('manual diagnostics window records deltas and shuts down its timer', () {
    var count = 0;
    final diagnostics = WalkDiagnostics(() => {'decode': count});
    expect(() => diagnostics.start('invalid', 0), throwsArgumentError);
    diagnostics.start('meleg séta', 120);
    count = 2;
    diagnostics.stop();
    expect(diagnostics.running, isFalse);
    expect(diagnostics.delta, {'decode': 2});
    expect(diagnostics.report(), contains('UI: n=0'));
    diagnostics.dispose();
  });
  test(
    'sequence stays invalid after slop or a second pointer until all UP',
    () {
      final gate = WalkTapSequence();
      gate.down(1, 10, 10, 18);
      expect(gate.up(1, 11, 12), isTrue);
      gate.down(1, 10, 10, 18);
      gate.move(30, 10);
      gate.move(10, 10);
      expect(gate.up(1, 10, 10), isFalse);
      gate.down(1, 10, 10, 18);
      gate.down(2, 20, 10, 18);
      expect(gate.up(2, 20, 10), isFalse);
      expect(gate.up(1, 10, 10), isFalse);
      gate.down(1, 10, 10, 18);
      gate.cancel(1);
      gate.down(3, 10, 10, 18);
      expect(gate.up(3, 10, 10), isTrue);
    },
  );
  test(
    'vector preparation is once per session, usable only after all layers',
    () async {
      final assets = _GatedAssets();
      final controller = WalkController(assets);
      final opening = controller.open();
      expect(identical(controller.open(), opening), isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(controller.usable, isFalse);
      for (final name in ['map', 'foreground', 'panda']) {
        final picture = _TrackedPicture();
        assets.pictures.add(picture);
        assets.pending[name]!.complete(picture);
        await Future<void>.delayed(Duration.zero);
        if (name != 'panda') expect(controller.usable, isFalse);
      }
      await opening;
      expect(controller.error, isNull);
      expect(controller.usable, isTrue);
      expect(assets.networkLoads, 1);
      expect(controller.counters()['vector_prepare'], 3);
      expect(controller.diagnostics.firstUsableMs, isNull);
      controller.confirmFrame();
      expect(controller.diagnostics.firstUsableMs, isNotNull);
      expect(controller.diagnostics.report(), contains('vector_prepare: 3'));
      await controller.open();
      expect(assets.pending.length, 3);
      controller.dispose();
      expect(assets.pictures.every((p) => p.disposals == 1), isTrue);
    },
  );

  test(
    'dispose during preparation releases completed and late pictures',
    () async {
      final assets = _GatedAssets();
      final controller = WalkController(assets);
      var notifications = 0;
      controller.addListener(() => notifications++);
      final opening = controller.open();
      await Future<void>.delayed(Duration.zero);
      final first = _TrackedPicture();
      assets.pending['map']!.complete(first);
      await Future<void>.delayed(Duration.zero);
      controller.dispose();
      final latePicture = _TrackedPicture();
      assets.pending['foreground']!.complete(latePicture);
      await opening;
      expect(first.disposals, 1);
      expect(latePicture.disposals, 1);
      expect(controller.scene, isNull);
      expect(notifications, 0);
      expect(assets.pending.containsKey('panda'), isFalse);
    },
  );

  for (final failedLayer in ['foreground', 'panda']) {
    test(
      'failure in $failedLayer releases all partial vectors without fallback',
      () async {
        final assets = _GatedAssets();
        final controller = WalkController(assets);
        final opening = controller.open();
        await Future<void>.delayed(Duration.zero);
        final completed = <_TrackedPicture>[];
        for (final name in ['map', 'foreground', 'panda']) {
          if (name == failedLayer) {
            assets.pending[name]!.completeError(StateError('invalid vector'));
            break;
          }
          final picture = _TrackedPicture();
          completed.add(picture);
          assets.pending[name]!.complete(picture);
          await Future<void>.delayed(Duration.zero);
        }
        await opening;
        expect(controller.error, isA<StateError>());
        expect(controller.scene, isNull);
        expect(controller.usable, isFalse);
        expect(completed.every((p) => p.disposals == 1), isTrue);
        controller.dispose();
        expect(completed.every((p) => p.disposals == 1), isTrue);
      },
    );
  }
}

class _TrackedPicture extends RetainedPicture {
  _TrackedPicture() : super.fromPicture(_emptyPicture());
  int disposals = 0;
  @override
  void dispose() {
    disposals++;
    super.dispose();
  }
}

class _GatedAssets implements WalkAssets {
  int networkLoads = 0;
  final pending = <String, Completer<RetainedPicture>>{};
  final pictures = <_TrackedPicture>[];
  @override
  Future<Map<String, dynamic>> loadNetwork() async {
    networkLoads++;
    final json =
        jsonDecode(File('assets/walkable_path/network.json').readAsStringSync())
            as Map<String, dynamic>;
    return {
      ...json,
      'vectors': {
        for (final name in ['map', 'foreground', 'panda']) name: name,
      },
    };
  }

  @override
  Future<RetainedPicture> loadVector(String asset) =>
      pending.putIfAbsent(asset, () => Completer<RetainedPicture>()).future;
}

ui.Picture _emptyPicture() {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder);
  return recorder.endRecording();
}
