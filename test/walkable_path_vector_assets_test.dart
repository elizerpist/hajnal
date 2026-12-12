import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/walkable_path/data/bundle_walk_assets.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/walkable_path/application/walk_controller.dart';
import 'package:hajnal/features/walkable_path/presentation/walk_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('actual bundled walk assets compile as three nonempty vectors', (
    tester,
  ) async {
    final bundle = _RecordingBundle();
    final assets = BundleWalkAssets(bundle: bundle);
    await tester.runAsync(() async {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      expect(
        manifest.listAssets().where(
          (p) => p.startsWith('assets/walkable_path/'),
        ),
        unorderedEquals([
          'assets/walkable_path/network.json',
          'assets/walkable_path/map.svg',
          'assets/walkable_path/foreground.svg',
          'assets/walkable_path/panda.svg',
        ]),
      );
      final json = await assets.loadNetwork();
      final paths = (json['vectors'] as Map).values.cast<String>().toList();
      expect(paths.length, 3);
      for (final path in paths) {
        final picture = await assets.loadVector(path);
        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder);
        // Actual render endpoints: a full map overview or the 128-unit actor.
        final factor = path.endsWith('panda.svg') ? 1.0 : .1;
        canvas.scale(factor);
        picture.draw(canvas);
        final recorded = recorder.endRecording();
        final image = await recorded.toImage(128, 128);
        final bytes = await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        final pixels = bytes!.buffer.asUint8List();
        var nonempty = 0;
        final colors = <int>{};
        for (var i = 0; i < pixels.length; i += 4) {
          if (pixels[i + 3] > 0) {
            nonempty++;
            colors.add(
              (pixels[i] << 16) | (pixels[i + 1] << 8) | pixels[i + 2],
            );
          }
        }
        expect(nonempty, greaterThan(5), reason: path);
        expect(colors.length, greaterThan(2), reason: path);
        image.dispose();
        recorded.dispose();
        picture.dispose();
      }
      expect(bundle.loads, ['assets/walkable_path/network.json', ...paths]);
    });
  });

  testWidgets('actual vector scene has separate cold and four warm controls', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = WalkController(BundleWalkAssets());
    await tester.runAsync(controller.open);
    expect(controller.error, isNull);
    expect(controller.vectorPreparations, 3);
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: WalkPage(controller: controller),
      ),
    );
    await tester.pump();
    expect(controller.usable, isTrue);
    expect(controller.diagnostics.firstUsableMs, isNotNull);
    debugPrint('SOFTWARE OPEN (not phone): ${controller.diagnostics.report()}');
    final first = controller.scene!.regions.singleWhere(
      (r) => r.route == 'kilato--kertmozi' && r.index == 1,
    );
    final target = controller.scene!.regions.singleWhere(
      (r) => r.route == first.route && r.index == 5,
    );
    final camera = tester
        .widget<InteractiveViewer>(find.byType(InteractiveViewer))
        .transformationController!;
    final x = first.polygon.fold(0.0, (v, p) => v + p.x) / 4;
    final y = first.polygon.fold(0.0, (v, p) => v + p.y) / 4;
    camera.value = Matrix4.identity()
      ..translateByDouble(206 - x * 1.3, 500 - y * 1.3, 0, 1)
      ..scaleByDouble(1.3, 1.3, 1, 1);
    for (var i = 0; i < 10; i++) {
      controller.addStep();
    }
    await tester.pump();
    for (final operation in ['drag', 'pinch', 'walk', 'drag+walk']) {
      if (operation == 'walk') {
        expect(controller.select(target.id), isTrue);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
      }
      final before = controller.counters();
      if (operation.contains('drag')) {
        await tester.dragFrom(const Offset(206, 530), const Offset(20, 0));
      } else if (operation == 'pinch') {
        final a = await tester.startGesture(const Offset(186, 530), pointer: 6);
        final b = await tester.startGesture(const Offset(226, 530), pointer: 7);
        await a.moveBy(const Offset(-10, 0));
        await b.moveBy(const Offset(10, 0));
        await tester.pump(const Duration(milliseconds: 20));
        await a.up();
        await b.up();
      }
      await tester.pump(const Duration(milliseconds: 50));
      final after = controller.counters();
      for (final key in [
        'vector_load_request',
        'vector_prepare',
        'static_creation',
        'overlay_compute',
        'page_build',
      ]) {
        expect(after[key], before[key], reason: '$operation/$key');
      }
      if (operation == 'walk') {
        expect(after['static_paint'], before['static_paint']);
        expect(after['actor_paint'], greaterThan(before['actor_paint']!));
      }
      if (operation == 'drag+walk') expect(controller.moving, isTrue);
      debugPrint(
        'SOFTWARE WARM $operation: '
        '${{for (final key in before.keys) key: after[key]! - before[key]!}}',
      );
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });

  for (final content in [
    '<image href="data:image/png;base64,abc"/>',
    '<image href="#hidden"/>',
    '<pattern id="p"><path d="M0 0h8v8z"/></pattern>',
    '<a.b:pattern xmlns:a.b="http://www.w3.org/2000/svg" id="p"/>',
    '<filter id="f"><feGaussianBlur stdDeviation="3"/></filter>',
    '<foreignObject/>',
    '<use href="https://example.invalid/map.svg#x"/>',
    '<path fill="url(external.svg#gradient)" d="M0 0h8v8z"/>',
  ]) {
    test(
      'adapter rejects non-vector dependency before decoding: $content',
      () async {
        final assets = BundleWalkAssets(
          bundle: _TextBundle(
            '<svg xmlns="http://www.w3.org/2000/svg" width="8" height="8">$content</svg>',
          ),
        );
        await expectLater(
          assets.loadVector('assets/walkable_path/map.svg'),
          throwsFormatException,
        );
      },
    );
  }

  test('adapter rejects unknown or raster resource path', () async {
    final assets = BundleWalkAssets(bundle: _TextBundle(''));
    await expectLater(
      assets.loadVector('assets/other/map.svg'),
      throwsFormatException,
    );
    await expectLater(
      assets.loadVector('assets/walkable_path/map.png'),
      throwsFormatException,
    );
  });
}

class _RecordingBundle extends CachingAssetBundle {
  final loads = <String>[];
  @override
  Future<ByteData> load(String key) {
    loads.add(key);
    return rootBundle.load(key);
  }
}

class _TextBundle extends CachingAssetBundle {
  _TextBundle(this.text);
  final String text;
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(Uint8List.fromList(utf8.encode(text)));
}
