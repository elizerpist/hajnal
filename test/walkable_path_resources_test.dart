import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/walkable_path/application/walk_tap_sequence.dart';
import 'package:hajnal/features/walkable_path/application/walk_controller.dart';
import 'package:hajnal/features/walkable_path/application/walk_diagnostics.dart';

import 'helpers/walk_hybrid_test_assets.dart';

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
      rasterFinishWallTime: DateTime.now().microsecondsSinceEpoch + 30000,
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
  testWidgets(
    'hybrid metadata and roads prepare once; raster coverage gates usable',
    (tester) async {
      final assets = HybridTestAssets();
      final controller = WalkController(assets);
      late WalkAssetGate gate;
      late Future<void> opening;
      await tester.runAsync(() async {
        gate = assets.gateNext('alkony36-road-1.svg');
        opening = controller.open();
        expect(identical(controller.open(), opening), isTrue);
        await gate.requested;
      });
      expect(controller.usable, isFalse);
      expect(assets.pictures.length, 1);
      gate.complete();
      await tester.runAsync(() => opening);
      expect(controller.error, isNull);
      expect(controller.usable, isFalse);
      expect(assets.catalogLoads, 1);
      expect(assets.jsonLoads.where((name) => name == 'graph.json').length, 1);
      expect(assets.vectorLoads, [
        'alkony36-road-0.svg',
        'alkony36-road-1.svg',
      ]);
      late WalkAssetGate foreground;
      await tester.runAsync(() async {
        foreground = assets.gateNext('alkony36-foreground-1.png');
        controller.updateViewport(hybridTestView);
        await foreground.requested;
      });
      expect(controller.usable, isFalse);
      foreground.complete();
      await tester.runAsync(() => controller.preparation);
      expect(controller.tiles.complete, isTrue);
      expect(controller.diagnostics.firstUsableMs, isNull);
      await tester.pump();
      controller.confirmFrame();
      expect(controller.usable, isTrue);
      expect(controller.diagnostics.firstUsableMs, isNotNull);
      expect(controller.counters()['vector_prepare'], 2);
      expect(
        assets.imageLoads,
        containsAll([
          'panda.png',
          'alkony36-base-1.png',
          'alkony36-foreground-1.png',
        ]),
      );
      expect(
        assets.imageLoads.where(
          (asset) =>
              asset.startsWith('alkony37-') && !asset.endsWith('-preview.png'),
        ),
        isEmpty,
      );
      final before = List<String>.of(assets.imageLoads);
      await tester.runAsync(controller.open);
      await tester.runAsync(() async {
        controller.updateViewport(hybridTestView);
        await controller.preparation;
      });
      await tester.pump();
      expect(assets.catalogLoads, 1);
      expect(assets.vectorLoads.length, 2);
      expect(assets.imageLoads, before);
      controller.dispose();
      assets.expectDisposedOnce();
    },
  );

  testWidgets(
    'dispose during road preparation releases completed and late pictures once',
    (tester) async {
      final assets = HybridTestAssets();
      final controller = WalkController(assets);
      late WalkAssetGate lateRoad;
      var notifications = 0;
      controller.addListener(() => notifications++);
      late Future<void> opening;
      await tester.runAsync(() async {
        lateRoad = assets.gateNext('alkony36-road-1.svg');
        opening = controller.open();
        await lateRoad.requested;
      });
      expect(assets.pictures.length, 1);
      controller.dispose();
      lateRoad.complete();
      await tester.runAsync(() => opening);
      await tester.pump();
      expect(assets.pictures.length, 2);
      expect(controller.scene, isNull);
      expect(notifications, 0);
      assets.expectDisposedOnce();
    },
  );

  testWidgets(
    'dispose during a raster decode releases the late handle without publishing',
    (tester) async {
      final assets = HybridTestAssets();
      final controller = WalkController(assets);
      await tester.runAsync(controller.open);
      late WalkAssetGate lateImage;
      await tester.runAsync(() async {
        lateImage = assets.gateNext('alkony36-base-1.png');
        controller.updateViewport(hybridTestView);
        await lateImage.requested;
      });
      final pose = controller.pose.value;
      var publications = 0;
      controller.tilesChanged.addListener(() => publications++);
      controller.dispose();
      lateImage.complete();
      await tester.runAsync(() => controller.preparation);
      await tester.pump();
      expect(publications, 0);
      expect(controller.pose.value, pose);
      expect(controller.cache.bytes, 0);
      expect(
        assets.images
            .where((image) => image.asset == 'alkony36-base-1.png')
            .length,
        1,
      );
      assets.expectDisposedOnce();
    },
  );

  for (final failedRoad in [0, 1]) {
    testWidgets(
      'failure in road $failedRoad releases every partial vector without fallback',
      (tester) async {
        final assets = HybridTestAssets();
        final controller = WalkController(assets);
        late WalkAssetGate gate;
        late Future<void> opening;
        await tester.runAsync(() async {
          gate = assets.gateNext('alkony36-road-$failedRoad.svg');
          opening = controller.open();
          await gate.requested;
        });
        gate.fail(StateError('invalid road vector'));
        await tester.runAsync(() => opening);
        expect(controller.error, isA<StateError>());
        expect(controller.scene, isNull);
        expect(controller.usable, isFalse);
        expect(assets.pictures.length, failedRoad);
        assets.expectDisposedOnce();
        expect(assets.imageLoads, isEmpty);
        controller.dispose();
        assets.expectDisposedOnce();
      },
    );
  }
}
