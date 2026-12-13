import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/walkable_path/data/bundle_walk_assets.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/walkable_path/application/walk_catalog.dart';
import 'package:hajnal/features/walkable_path/presentation/walk_page.dart';

import 'helpers/walk_hybrid_test_assets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'actual hybrid bundle has every catalog byte and only runtime resources',
    (tester) async {
      await tester.runAsync(() async {
        final assets = BundleWalkAssets();
        final raw = await assets.loadCatalog();
        final catalog = WalkCatalog.fromJson(raw);
        final expected = <String>{
          'assets/walkable_hybrid/catalog.json',
          catalog.graph,
          catalog.panda.asset,
        };
        for (final map in catalog.maps) {
          expected.addAll([map.preview, map.geometry, map.roads]);
          final roads = await assets.loadJson(map.roads);
          final recorder = ui.PictureRecorder();
          final canvas = ui.Canvas(recorder)..scale(.1);
          for (final row in roads['chunks']) {
            expected.add(row['asset'] as String);
            final picture = await assets.loadVector(row['asset'] as String);
            canvas.save();
            if (row['clipBounds'] == true) {
              canvas.clipRect(rect(row['bounds']), doAntiAlias: false);
            }
            picture.draw(canvas);
            canvas.restore();
            picture.dispose();
          }
          final picture = recorder.endRecording();
          final image = await picture.toImage(128, 160);
          final pixels = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!.buffer.asUint8List();
          expect(
            [
              for (var i = 3; i < pixels.length; i += 4)
                if (pixels[i] > 0) 1,
            ].length,
            greaterThan(100),
            reason: map.id,
          );
          image.dispose();
          picture.dispose();
          final preview = await assets.loadImage(map.preview);
          expect(preview.image.width, 160);
          expect(preview.image.height, 160);
          preview.dispose();
        }
        for (final tile in catalog.tiles.values) {
          if (tile.asset != null) expected.add(tile.asset!);
        }
        final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
        expect(
          manifest.listAssets().where(
            (p) => p.startsWith('assets/walkable_hybrid/'),
          ),
          unorderedEquals(expected),
        );
        expect(
          manifest.listAssets().where(
            (p) => p.startsWith('assets/walkable_path/'),
          ),
          isEmpty,
        );
        for (final path in expected) {
          final bytes = await rootBundle.load(path);
          expect(
            bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
            orderedEquals(File(path).readAsBytesSync()),
            reason: path,
          );
        }
        final panda = await assets.loadImage(catalog.panda.asset);
        expect(panda.image.width, 512);
        expect(panda.image.height, 512);
        panda.dispose();
      });
    },
  );

  for (final map in ['alkony36', 'alkony37']) {
    testWidgets(
      'actual $map cold coverage and four warmed operations stay isolated',
      (tester) async {
        tester.view.physicalSize = const Size(412, 892);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        late AsyncWalkTestController c;
        await tester.runAsync(() async {
          c = AsyncWalkTestController(BundleWalkAssets(), Zone.current);
          await c.open();
        });
        expect(c.error, isNull);
        await tester.pumpWidget(
          MaterialApp(
            theme: hajnalTheme(),
            home: WalkPage(controller: c),
          ),
        );
        Future<void> ready() async {
          await settleWalkPage(tester, c);
          expect(c.error, isNull);
          expect(c.usable, isTrue);
          expect(c.tiles.complete, isTrue);
        }

        await ready();
        if (map == 'alkony37') {
          await tester.runAsync(() => c.switchMap(map));
          await tester.pump();
          await ready();
        }
        final camera = tester
            .widget<InteractiveViewer>(find.byType(InteractiveViewer))
            .transformationController!;
        final initial = camera.value.clone();
        Future<void> gesture(String operation) async {
          if (operation.contains('drag')) {
            final finger = await tester.startGesture(const Offset(206, 530));
            await finger.moveBy(const Offset(24, 0));
            await tester.pump(const Duration(milliseconds: 16));
            await finger.moveBy(const Offset(24, 0));
            await tester.pump(const Duration(milliseconds: 100));
            await finger.up();
          } else if (operation == 'pinch') {
            final a = await tester.startGesture(
                  const Offset(106, 530),
                  pointer: 6,
                ),
                b = await tester.startGesture(
                  const Offset(306, 530),
                  pointer: 7,
                );
            await a.moveBy(const Offset(-24, 0));
            await b.moveBy(const Offset(24, 0));
            await tester.pump(const Duration(milliseconds: 100));
            await a.up();
            await b.up();
          }
          await tester.pump(const Duration(milliseconds: 40));
        }

        // Replay the actual above-slop camera path, then return to its start.
        // A sub-slop drag is a tap and can legitimately select a road segment.
        for (final operation in ['drag', 'pinch', 'drag']) {
          await gesture(operation);
          await ready();
        }
        camera.value = initial;
        await ready();
        for (var i = 0; i < 10; i++) {
          c.addStep();
        }
        await ready();
        final target = c.scene!.regions.singleWhere(
          (r) => r.route == 'kilato--kertmozi' && r.index == 5,
        );
        for (final operation in ['drag', 'pinch', 'walk', 'drag+walk']) {
          if (operation == 'walk') {
            expect(c.select(target.id), isTrue);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 20));
          }
          final before = c.counters();
          await gesture(operation);
          final after = c.counters();
          for (final key in [
            'vector_prepare',
            'static_creation',
            'overlay_compute',
            'page_build',
            'decode',
            'cache_miss',
          ]) {
            expect(after[key], before[key], reason: '$map/$operation/$key');
          }
          if (operation.contains('drag')) {
            expect(after['pan_event'], greaterThan(before['pan_event']!));
          } else if (operation == 'pinch') {
            expect(after['pinch_event'], greaterThan(before['pinch_event']!));
          }
          if (operation == 'walk') {
            for (final key in [
              'base_paint',
              'decoration_paint',
              'road_paint',
              'foreground_paint',
              'overlay_paint',
            ]) {
              expect(after[key], before[key], reason: key);
            }
            expect(
              after['movement_tick'],
              greaterThan(before['movement_tick']!),
            );
          }
          if (operation == 'drag+walk') {
            expect(c.moving, isTrue);
            expect(
              after['pan_during_movement'],
              greaterThan(before['pan_during_movement']!),
            );
          }
          debugPrint(
            'SOFTWARE $map $operation: ${{for (final key in before.keys) key: after[key]! - before[key]!}}',
          );
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        c.dispose();
        expect(c.cache.bytes, 0);
      },
    );
  }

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
          assets.loadVector('assets/walkable_hybrid/alkony36/roads/000.svg'),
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
      assets.loadVector('assets/walkable_hybrid/map.png'),
      throwsFormatException,
    );
  });
}

class _TextBundle extends CachingAssetBundle {
  _TextBundle(this.text);
  final String text;
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(Uint8List.fromList(utf8.encode(text)));
}
