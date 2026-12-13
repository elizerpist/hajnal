import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/raster_image.dart';
import 'package:hajnal/core/retained_picture.dart';
import 'package:hajnal/features/walkable_path/application/walk_assets.dart';
import 'package:hajnal/features/walkable_path/application/walk_camera_view.dart';
import 'package:hajnal/features/walkable_path/application/walk_controller.dart';

const hybridTestView = WalkCameraView(
  scale: 1,
  x: -250,
  y: -700,
  width: 412,
  height: 892,
  dpr: 1,
);

/// Keeps resource preparation in the I/O zone captured by tester.runAsync.
/// The test error zone is preserved; gestures, tickers and frames stay fake-time.
class AsyncWalkTestController extends WalkController {
  AsyncWalkTestController(super.assets, this.ioZone);
  final Zone ioZone;

  @override
  Future<void> open() => ioZone.run(super.open);

  @override
  void updateViewport(
    WalkCameraView view, {
    bool pan = false,
    bool pinch = false,
  }) => ioZone.run(() => super.updateViewport(view, pan: pan, pinch: pinch));

  @override
  Future<void> switchMap(String id) => ioZone.run(() => super.switchMap(id));
}

/// Drains page-triggered preparation replacements between real I/O and frames.
/// A spinner alone cannot advance native work in WidgetTester fake time.
Future<void> settleWalkPage(
  WidgetTester tester,
  WalkController controller,
) async {
  await tester.pump();
  expect(
    await tester.runAsync(() async {
      await controller.open();
      return true;
    }),
    isTrue,
  );
  expect(controller.error, isNull);
  expect(controller.scene, isNotNull);
  for (var turn = 0; turn < 10; turn++) {
    final pending = controller.preparation;
    final prepared = await tester.runAsync(() async {
      await pending.timeout(const Duration(seconds: 10));
      final watch = Stopwatch()..start();
      // Warm controls begin after optional prediction has also finished.
      while (controller.cache.queueLength > 0) {
        if (watch.elapsed > const Duration(seconds: 10)) {
          throw StateError('Walk fixture resource queue did not become idle');
        }
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      return true;
    });
    expect(prepared, isTrue, reason: 'Resource preparation failed');
    await tester.pump();
    // HUD layout may replace preparation at a frame boundary; drain that
    // resource operation too, rather than pumping a spinner in fake time.
    if (!controller.switching &&
        identical(pending, controller.preparation) &&
        controller.cache.queueLength == 0) {
      expect(controller.error, isNull);
      expect(controller.switchError, isNull);
      expect(controller.usable, isTrue);
      return;
    }
  }
  fail('Walk preparation did not settle: ${controller.diagnosticContext()}');
}

Map<String, dynamic> fakeCatalog() => {
  'version': 1,
  'revision': 'synthetic',
  'graph': 'graph.json',
  'panda': {
    'asset': 'panda.png',
    'width': 24.64,
    'height': 24.64,
    'pixelWidth': 4,
    'pixelHeight': 4,
    'foot': [12.32, 21.56],
  },
  'maps': [
    for (final id in ['alkony36', 'alkony37'])
      {
        'id': id,
        'name': id == 'alkony36' ? 'Klasszikus' : 'Hegyvidék',
        'preview': '$id-preview.png',
        'previewPixelWidth': 4,
        'previewPixelHeight': 4,
        'geometry': '$id-geometry.json',
        'roads': '$id-roads.json',
        'width': 1219,
        'height': 1084.2,
        'layers': [
          for (final layer in ['base', 'foreground'])
            {
              'id': layer,
              'position': layer,
              'levels': [
                for (final density in [1, 2, 4, 8, 16])
                  {
                    'density': density,
                    'columns': 1,
                    'rows': 1,
                    'tiles': [
                      {
                        'row': 0,
                        'column': 0,
                        'asset': '$id-$layer-$density.png',
                        'sha256': '0' * 64,
                        'pixelWidth': 4,
                        'pixelHeight': 4,
                        'core': [0, 0, 4, 4],
                        'gutter': 2,
                        'source': [0, 0, 4, 4],
                        'dest': [0, 0, 1219, 1084.2],
                      },
                    ],
                  },
              ],
            },
        ],
      },
  ],
};

/// One explicitly requested response; completion never depends on wall time.
class WalkAssetGate {
  final _requested = Completer<void>();
  final _response = Completer<void>();
  Future<void> get requested =>
      _requested.future.timeout(const Duration(seconds: 10));
  void complete() => _response.complete();
  void fail(Object error) => _response.completeError(error);
  Future<void> wait() {
    _requested.complete();
    return _response.future;
  }
}

class HybridTestAssets implements WalkAssets {
  HybridTestAssets()
    : original = _read('assets/walkable_path/network.json'),
      graph = _read('assets/walkable_hybrid/graph.json');

  final Map<String, dynamic> original, graph;
  final jsonLoads = <String>[];
  final imageLoads = <String>[];
  final vectorLoads = <String>[];
  final images = <TrackedWalkImage>[];
  final pictures = <TrackedWalkPicture>[];
  final _gates = <String, Queue<WalkAssetGate>>{};
  int catalogLoads = 0;

  // Create inside tester.runAsync, in the same zone as the resource request.
  WalkAssetGate gateNext(String asset) {
    final gate = WalkAssetGate();
    (_gates[asset] ??= Queue()).add(gate);
    return gate;
  }

  Future<void> _wait(String asset) async {
    final queue = _gates[asset];
    if (queue != null && queue.isNotEmpty) await queue.removeFirst().wait();
  }

  @override
  Future<Map<String, dynamic>> loadCatalog() async {
    catalogLoads++;
    await _wait('catalog.json');
    return fakeCatalog();
  }

  @override
  Future<Map<String, dynamic>> loadJson(String asset) async {
    jsonLoads.add(asset);
    await _wait(asset);
    if (asset == 'graph.json') return _copy(graph);
    if (asset.endsWith('-roads.json')) {
      final map = asset.split('-').first;
      return {
        'version': 1,
        'chunks': [
          for (var index = 0; index < 2; index++)
            {
              'asset': '$map-road-$index.svg',
              'bounds': [0, 0, 1219, 1084.2],
              'sha256': '0' * 64,
            },
        ],
      };
    }
    if (!asset.endsWith('-geometry.json')) {
      throw StateError('Unexpected JSON asset: $asset');
    }
    final geometry = _copy(original);
    if (asset.startsWith('alkony37')) {
      for (final point in (geometry['nodes'] as Map).values) {
        point[0] += 10;
      }
      for (final segment in geometry['segments']) {
        for (final field in ['polygon', 'samples']) {
          for (final point in segment[field]) {
            point[0] += 10;
          }
        }
      }
    }
    return geometry;
  }

  @override
  Future<RetainedPicture> loadVector(String asset) async {
    vectorLoads.add(asset);
    await _wait(asset);
    final picture = TrackedWalkPicture();
    pictures.add(picture);
    return picture;
  }

  @override
  Future<RasterImage> loadImage(String asset) async {
    imageLoads.add(asset);
    await _wait(asset);
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawRect(
      const ui.Rect.fromLTWH(0, 0, 4, 4),
      ui.Paint()..color = const ui.Color(0xff775588),
    );
    final picture = recorder.endRecording();
    // Page-owned FakeAsync preparation must not await a native image callback.
    final image = picture.toImageSync(4, 4);
    picture.dispose();
    final result = TrackedWalkImage(asset, image);
    images.add(result);
    return result;
  }

  void expectDisposedOnce() {
    for (final image in images) {
      expect(image.disposals, 1, reason: image.asset);
    }
    for (final picture in pictures) {
      expect(picture.disposals, 1);
    }
  }
}

class TrackedWalkImage extends RasterImage {
  TrackedWalkImage(this.asset, super.image);
  final String asset;
  int disposals = 0;
  @override
  void dispose() {
    disposals++;
    super.dispose();
  }
}

class TrackedWalkPicture extends RetainedPicture {
  TrackedWalkPicture() : super.fromPicture(_emptyPicture());
  int disposals = 0;
  @override
  void dispose() {
    disposals++;
    super.dispose();
  }
}

Future<void> prepareWalk(WidgetTester tester, WalkController controller) async {
  await tester.runAsync(controller.open);
  await tester.runAsync(() async {
    controller.updateViewport(hybridTestView);
    await controller.preparation;
  });
  await tester.pump();
  controller.confirmFrame();
  expect(controller.usable, isTrue);
}

Future<void> commitWalkMap(
  WidgetTester tester,
  WalkController controller,
  String id,
) async {
  await tester.runAsync(() => controller.switchMap(id));
  await tester.pump();
  controller.confirmFrame();
  expect(controller.mapKey, id);
}

Map<String, dynamic> _read(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
Map<String, dynamic> _copy(Map<String, dynamic> value) =>
    jsonDecode(jsonEncode(value)) as Map<String, dynamic>;
ui.Picture _emptyPicture() {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder);
  return recorder.endRecording();
}
