import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/raster_asset_cache.dart';
import 'package:hajnal/core/raster_image.dart';
import 'package:hajnal/features/walkable_path/application/walk_tap_sequence.dart';
import 'package:hajnal/features/walkable_path/application/walk_assets.dart';
import 'package:hajnal/features/walkable_path/application/walk_controller.dart';
import 'package:hajnal/features/walkable_path/application/walk_diagnostics.dart';

Future<RasterImage> tinyImage() async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(
    const ui.Rect.fromLTWH(0, 0, 4, 4),
    ui.Paint()..color = const ui.Color(0xff775588),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(4, 4);
  picture.dispose();
  return RasterImage(image);
}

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
  test('only the current viewport can publish first usable', () async {
    final assets = _GatedAssets();
    final controller = WalkController(assets);
    await controller.open();
    await controller.open();
    expect(assets.networkLoads, 1);
    final first = controller.viewport((x: 0, y: 0, width: 10, height: 10));
    await Future<void>.delayed(Duration.zero);
    final second = controller.viewport((x: 900, y: 900, width: 10, height: 10));
    assets.pending['assets/walkable_path/tiles/0_0.png']!.complete(
      await tinyImage(),
    );
    await first;
    expect(controller.usable, isFalse);
    await Future<void>.delayed(Duration.zero);
    assets.pending['assets/walkable_path/tiles/3_3.png']!.complete(
      await tinyImage(),
    );
    await second;
    expect(controller.usable, isTrue);
    controller.confirmFrame();
    expect(controller.diagnostics.firstUsableMs, isNotNull);
    controller.dispose();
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
  test('tile cache is byte bounded, pins viewport, reuses warm data', () async {
    var changed = 0;
    final cache = RasterAssetCache(
      (_) => tinyImage(),
      () => changed++,
      maximumBytes: 128,
    );
    await cache.prepare({'a', 'b'});
    expect(cache.bytes, 128);
    expect(cache.decodes, 2);
    await cache.prepare({'b', 'c'});
    expect(cache['a'], isNull);
    expect(cache['b'], isNotNull);
    expect(cache['c'], isNotNull);
    expect(cache.bytes, 128);
    expect(cache.decodes, 3);
    expect(changed, 3);
    await cache.prepare({'c', 'b'});
    expect(cache.decodes, 3);
    expect(cache.misses, 3);
    expect(changed, 3);
    cache.dispose();
    expect(cache.bytes, 0);
  });
  test(
    'an over-budget viewport fails without retaining excess bytes',
    () async {
      final cache = RasterAssetCache(
        (_) => tinyImage(),
        () {},
        maximumBytes: 128,
      );
      await cache.prepare({'a', 'b'});
      await expectLater(cache.prepare({'a', 'b', 'c'}), throwsStateError);
      expect(cache.bytes, 128);
      expect(cache['c'], isNull);
      await cache.prepare({'b', 'c'});
      expect(cache.bytes, 128);
      expect(cache['c'], isNotNull);
      cache.dispose();
    },
  );
  test(
    'superseded view is not preloaded and disposal cancels publication',
    () async {
      final pending = Completer<RasterImage>();
      var calls = 0, publications = 0;
      final cache = RasterAssetCache((_) {
        calls++;
        return pending.future;
      }, () => publications++);
      final first = cache.prepare({'a', 'b', 'c'});
      await Future<void>.delayed(Duration.zero);
      final newer = cache.prepare({'a'});
      cache.dispose();
      pending.complete(await tinyImage());
      await first;
      await newer;
      expect(calls, 1);
      expect(publications, 0);
      expect(cache.bytes, 0);
    },
  );
}

class _GatedAssets implements WalkAssets {
  int networkLoads = 0;
  final pending = <String, Completer<RasterImage>>{};
  @override
  Future<Map<String, dynamic>> loadNetwork() async {
    networkLoads++;
    return jsonDecode(
          File('assets/walkable_path/network.json').readAsStringSync(),
        )
        as Map<String, dynamic>;
  }

  @override
  Future<RasterImage> loadImage(String asset) => asset.endsWith('panda.png')
      ? tinyImage()
      : pending.putIfAbsent(asset, () => Completer<RasterImage>()).future;
}
