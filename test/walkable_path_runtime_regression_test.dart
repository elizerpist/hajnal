import 'dart:math' as math;
import 'dart:ui' show Rect, Canvas, PictureRecorder, Size;
import 'package:flutter/material.dart' show TransformationController;
import 'package:hajnal/features/walkable_path/presentation/walk_painters.dart';
import 'package:hajnal/features/walkable_path/application/walk_tiles.dart';
import 'package:hajnal/core/raster_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:hajnal/features/walkable_path/application/walk_camera_view.dart';
import 'package:hajnal/features/walkable_path/application/walk_catalog.dart';
import 'package:hajnal/features/walkable_path/application/walk_controller.dart';
import 'package:hajnal/features/walkable_path/application/walk_view_data.dart';
import 'helpers/walk_hybrid_test_assets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('fractional density identifiers cannot impersonate required LODs', () {
    final json = fakeCatalog();
    for (final level in json['maps'][0]['layers'][0]['levels']) {
      level['density'] += .5;
    }
    expect(() => WalkCatalog.fromJson(json), throwsFormatException);
  });
  testWidgets('large density changes retain only the nearest hysteresis band', (
    tester,
  ) async {
    late WalkController c;
    await tester.runAsync(() async {
      c = WalkController(HybridTestAssets());
    });
    addTearDown(c.dispose);
    await prepareWalk(tester, c);
    Future<void> viewport(double scale, double dpr) async {
      await tester.runAsync(() async {
        c.updateViewport(
          WalkCameraView(
            scale: scale,
            x: -250,
            y: -700,
            width: 412,
            height: 892,
            dpr: dpr,
          ),
        );
        await c.preparation;
      });
    }

    await viewport(4, 4);
    expect(c.desiredDensity, 16);
    await viewport(3.9, 1);
    expect(c.desiredDensity, 8);
    await viewport(3.3, 1);
    expect(c.desiredDensity, 4);
    await viewport(1.6, 1);
    expect(c.desiredDensity, 2);
    await viewport(.9, 1);
    expect(c.desiredDensity, 2);
    await viewport(.84, 1);
    expect(c.desiredDensity, 1);
  });
  test('prediction prioritizes the pan direction and fixed zoom focus', () {
    const start = WalkCameraView(
      scale: 1,
      x: 0,
      y: 0,
      width: 412,
      height: 892,
      dpr: 1,
    );
    const pan = WalkCameraView(
      scale: 1,
      x: -64,
      y: 0,
      width: 412,
      height: 892,
      dpr: 1,
    );
    final forward = walkPrefetchFocus(start, pan);
    expect(forward.x, greaterThan(pan.visible.center.dx));
    const zoom = WalkCameraView(
      scale: 2,
      x: -100,
      y: -200,
      width: 412,
      height: 892,
      dpr: 1,
    );
    final focus = walkPrefetchFocus(start, zoom);
    expect(focus, (x: 100.0, y: 200.0));
    WalkTile tile(String id, double x, double y) => WalkTile(
      id,
      id,
      1,
      Rect.fromLTWH(x, y, 20, 20),
      const Rect.fromLTWH(0, 0, 20, 20),
      false,
      1600,
    );
    final candidates = [
      tile('behind', 50, 400),
      tile('ahead', forward.x - 10, forward.y - 10),
      tile('focus', 90, 190),
    ];
    expect(prioritizeWalkTiles(candidates, forward).first.key, 'ahead');
    expect(prioritizeWalkTiles(candidates, focus).first.key, 'focus');
  });
  testWidgets(
    'all six painters have independent counters and only rasters are static',
    (tester) async {
      late WalkController c;
      await tester.runAsync(() async {
        c = WalkController(HybridTestAssets());
      });
      await prepareWalk(tester, c);
      final recorder = PictureRecorder(), camera = TransformationController();
      final canvas = Canvas(recorder);
      addTearDown(() {
        camera.dispose();
        c.dispose();
      });
      for (final position in ['base', 'decoration', 'foreground']) {
        WalkMapPainter(
          c,
          camera,
          position: position,
        ).paint(canvas, const Size(412, 892));
      }
      WalkBaseRoadPainter(c, camera).paint(canvas, const Size(412, 892));
      WalkRoadPainter(
        c,
        camera,
        c.scene!.painting,
      ).paint(canvas, const Size(412, 892));
      WalkActorPainter(c, camera).paint(canvas, const Size(412, 892));
      final picture = recorder.endRecording();
      addTearDown(picture.dispose);
      final counts = c.counters();
      for (final key in [
        'base_paint',
        'decoration_paint',
        'foreground_paint',
        'road_paint',
        'overlay_paint',
        'actor_paint',
      ]) {
        expect(counts[key], 1, reason: key);
      }
      expect(counts['static_paint'], 3);
    },
  );
  testWidgets('invalid road bounds are rejected before acquiring a picture', (
    tester,
  ) async {
    final assets = _BadBoundsAssets();
    final c = WalkController(assets);
    await tester.runAsync(c.open);
    expect(c.error, isA<FormatException>());
    expect(assets.vectorLoads, isEmpty);
    c.dispose();
    expect(assets.pictures.every((p) => p.disposals == 1), isTrue);
  });
  testWidgets(
    'quiet confirmed switch expires old tile leases before pressure',
    (tester) async {
      late HybridTestAssets assets;
      late WalkController c;
      await tester.runAsync(() async {
        assets = HybridTestAssets();
        c = WalkController(assets);
      });
      await prepareWalk(tester, c);
      final old = assets.images
          .where((i) => i.asset.startsWith('alkony36-base-'))
          .toList();
      await commitWalkMap(tester, c, 'alkony37');
      c.memoryPressure();
      expect(
        old,
        everyElement(predicate<TrackedWalkImage>((i) => i.disposals == 1)),
      );
      expect(
        assets.images
            .where((i) => i.asset == 'alkony37-base-1.png')
            .last
            .disposals,
        0,
      );
      c.dispose();
    },
  );
  testWidgets('resize between ready and commit cannot publish stale camera', (
    tester,
  ) async {
    late WalkController c;
    await tester.runAsync(() async {
      c = WalkController(HybridTestAssets());
    });
    await prepareWalk(tester, c);
    await tester.runAsync(() => c.switchMap('alkony37'));
    c.updateViewport(
      const WalkCameraView(
        scale: 1.3,
        x: -250,
        y: -700,
        width: 320,
        height: 640,
        dpr: 4,
      ),
    );
    await tester.pump();
    expect(c.mapKey, 'alkony36');
    await tester.runAsync(() => c.preparation);
    await tester.pump();
    c.confirmFrame();
    expect(c.mapKey, 'alkony37');
    expect(c.currentView!.width, 320);
    expect(c.currentView!.height, 640);
    expect(c.currentView!.dpr, 4);
    c.dispose();
  });
  testWidgets(
    'resize after commit still prepares current target before confirmation',
    (tester) async {
      late WalkController c;
      await tester.runAsync(() async {
        c = WalkController(HybridTestAssets());
      });
      await prepareWalk(tester, c);
      await tester.runAsync(() => c.switchMap('alkony37'));
      await tester.pump();
      expect(c.mapKey, 'alkony37');
      expect(c.switching, isTrue);
      await tester.runAsync(() async {
        c.updateViewport(
          const WalkCameraView(
            scale: 1.3,
            x: -250,
            y: -700,
            width: 320,
            height: 640,
            dpr: 4,
          ),
        );
        await c.preparation;
      });
      await tester.pump();
      c.confirmFrame();
      expect(c.desiredDensity, 8);
      expect(c.tiles.density, greaterThanOrEqualTo(5.2));
      c.dispose();
    },
  );
  testWidgets('switch sample closes after frame confirmation and only once', (
    tester,
  ) async {
    late WalkController c;
    await tester.runAsync(() async {
      c = WalkController(HybridTestAssets());
    });
    await prepareWalk(tester, c);
    await tester.runAsync(() => c.switchMap('alkony37'));
    expect(c.diagnostics.switches, isEmpty);
    await tester.pump();
    expect(c.diagnostics.switches, isEmpty);
    c.confirmFrame();
    expect(c.diagnostics.switches.length, 1);
    c.confirmFrame();
    expect(c.diagnostics.switches.length, 1);
    c.dispose();
  });
  testWidgets('optional prefetch cannot hold back required usable coverage', (
    tester,
  ) async {
    late WalkController c;
    late WalkAssetGate optional;
    await tester.runAsync(() async {
      final assets = HybridTestAssets();
      c = WalkController(assets);
      await c.open();
      optional = assets.gateNext('alkony36-base-2.png');
      c.updateViewport(hybridTestView);
      await optional.requested;
    });
    await tester.pump();
    c.confirmFrame();
    expect(c.usable, isTrue);
    expect(c.tiles.complete, isTrue);
    expect(c.diagnostics.firstUsableMs, isNotNull);
    optional.complete();
    await tester.runAsync(() => c.preparation);
    c.dispose();
  });
  testWidgets(
    'painted bad background counts actor-only frames and visible duration',
    (tester) async {
      late WalkController c;
      await tester.runAsync(() async {
        c = WalkController(HybridTestAssets());
      });
      await prepareWalk(tester, c);
      c.tiles = WalkTileSnapshot(c.tiles.layers, c.tiles.keys, false, .5);
      c.paintedFrame();
      tester.binding.scheduleFrame();
      await tester.pump();
      tester.binding.scheduleFrame();
      await tester.pump(const Duration(milliseconds: 16));
      tester.binding.scheduleFrame();
      await tester.pump(const Duration(milliseconds: 16));
      expect(c.counters()['undersampled_frame'], 3);
      expect(c.counters()['incomplete_frame'], 3);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 12)),
      );
      final before = c.counters()['total_undersampled_us']!;
      expect(before, greaterThan(0));
      expect(c.counters()['total_incomplete_us'], greaterThan(0));
      c.setBackground(true);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 15)),
      );
      final paused = c.counters()['total_undersampled_us']!;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 15)),
      );
      expect(c.counters()['total_undersampled_us'], paused);
      c.setBackground(false);
      tester.binding.scheduleFrame();
      await tester.pump(const Duration(milliseconds: 16));
      expect(c.counters()['undersampled_frame'], 4);
      c.tiles = WalkTileSnapshot(c.tiles.layers, c.tiles.keys, true, 16);
      c.paintedFrame();
      tester.binding.scheduleFrame();
      await tester.pump(const Duration(milliseconds: 16));
      final ended = c.counters()['total_undersampled_us']!;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      expect(c.counters()['total_undersampled_us'], ended);
      expect(
        c.counters()['longest_undersampled_us'],
        greaterThanOrEqualTo(before),
      );
      expect(tester.binding.hasScheduledFrame, isFalse);
      c.dispose();
    },
  );
  testWidgets(
    'beginClose cancels work and spending but keeps painted resources live',
    (tester) async {
      late HybridTestAssets assets;
      late WalkController c;
      await tester.runAsync(() async {
        assets = HybridTestAssets();
        c = WalkController(assets);
      });
      await prepareWalk(tester, c);
      c.addStep();
      final visible = assets.images.where((i) => i.disposals == 0).toList();
      c.beginClose();
      c.addStep();
      expect(c.balance, 1);
      expect(c.canAdvance, isFalse);
      expect(visible.every((i) => i.disposals == 0), isTrue);
      await tester.runAsync(() => c.switchMap('alkony37'));
      expect(c.mapKey, 'alkony36');
      c.dispose();
      assets.expectDisposedOnce();
    },
  );

  for (final dpr in [3.0, 4.0]) {
    testWidgets('manifest grid budgets two rounded LOD scenes at DPR$dpr', (
      tester,
    ) async {
      late _GridAssets assets;
      late WalkController c;
      await tester.runAsync(() async {
        assets = _GridAssets();
        c = WalkController(assets);
        await c.open();
        c.updateViewport(
          WalkCameraView(
            scale: 1.34,
            x: -250,
            y: -400,
            width: 412,
            height: 892,
            dpr: dpr,
          ),
        );
        await c.preparation;
      });
      await tester.pump();
      c.confirmFrame();
      expect(c.usable, isTrue);
      final before = c.cache.maximumBytes;
      final map = c.catalog!.map(c.mapKey), view = c.currentView!;
      final required = {
        ...map.baselineKeys,
        for (final layer in map.layers)
          for (final tile
              in layer.levels
                  .firstWhere((l) => l.density == c.desiredDensity)
                  .tilesIn(view.visible))
            if (tile.asset != null) tile.key,
      };
      final requiredBytes =
          required.fold<int>(
            0,
            (sum, key) => sum + c.catalog!.tiles[key]!.decodedBytes,
          ) +
          c.catalog!.panda.decodedBytes +
          c.catalog!.maps.fold<int>(0, (sum, map) => sum + map.previewBytes);
      expect(
        c.cache.bytes - requiredBytes,
        lessThanOrEqualTo(16 * 1024 * 1024),
      );
      await tester.runAsync(() => c.switchMap('alkony37'));
      debugPrint(
        'Simulated manifest DPR$dpr: budget=${c.cache.maximumBytes}, active=${c.cache.bytes}, peak=${c.cache.peakBytes}, reserved=${c.cache.reservedBytes} bytes',
      );
      expect(c.cache.maximumBytes, greaterThan(256 * 1024 * 1024));
      expect(c.cache.peakBytes, lessThanOrEqualTo(c.cache.maximumBytes));
      await tester.pump();
      c.confirmFrame();
      c.memoryPressure();
      expect(c.cache.maximumBytes, lessThan(before * 2));
      expect(c.cache.bytes, lessThanOrEqualTo(c.cache.maximumBytes));
      expect(c.cache.reservedBytes, 0);
      c.dispose();
      assets.expectDisposedOnce();
    });
  }
}

class _BadBoundsAssets extends HybridTestAssets {
  @override
  Future<Map<String, dynamic>> loadJson(String asset) async {
    final result = await super.loadJson(asset);
    if (asset.endsWith('-roads.json')) {
      result['chunks'][0]['bounds'] = [0, 0, -1, 1];
    }
    return result;
  }
}

// Real 512-core geometry/byte sizes without allocating hundreds of MiB in tests.
class _GridAssets extends HybridTestAssets {
  final _bytes = <String, int>{};
  @override
  Future<Map<String, dynamic>> loadCatalog() async {
    final json = fakeCatalog();
    for (final map in json['maps']) {
      for (final layer in map['layers']) {
        for (final level in layer['levels']) {
          final d = level['density'] as int;
          final columns = (1219 * d / 512).ceil(),
              rows = (1084.2 * d / 512).ceil();
          level['columns'] = columns;
          level['rows'] = rows;
          final cells = <Map<String, dynamic>>[];
          for (var row = 0; row < rows; row++) {
            for (var col = 0; col < columns; col++) {
              final width = math.min(512 / d, 1219 - col * 512 / d),
                  height = math.min(512 / d, 1084.2 - row * 512 / d);
              final pw = (width * d).ceil() + 4, ph = (height * d).ceil() + 4;
              final asset = '${map['id']}-${layer['id']}-$d-$row-$col.png';
              _bytes[asset] = pw * ph * 4;
              cells.add({
                'row': row,
                'column': col,
                'asset': asset,
                'sha256': '0' * 64,
                'pixelWidth': pw,
                'pixelHeight': ph,
                'source': [2, 2, width * d, height * d],
                'dest': [col * 512 / d, row * 512 / d, width, height],
              });
            }
          }
          level['tiles'] = cells;
        }
      }
    }
    return json;
  }

  @override
  Future<RasterImage> loadImage(String asset) async {
    final image = await super.loadImage(asset);
    return _BudgetImage(image, _bytes[asset] ?? image.bytes);
  }
}

class _BudgetImage extends RasterImage {
  _BudgetImage(this.original, this.size) : super(original.image);
  final RasterImage original;
  final int size;
  @override
  int get bytes => size;
  @override
  void dispose() => original.dispose();
}
