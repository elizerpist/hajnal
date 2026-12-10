import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/presentation/forest_picture_catalog.dart';

const _svg = '''
<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">
<rect x="0" y="0" width="64" height="128" fill="#ff0000"/>
<rect x="64" y="0" width="64" height="128" fill="#00ff00"/>
</svg>
''';

class _SvgBundle extends CachingAssetBundle {
  final Map<String, int> loads = {};
  final Set<String> missing = {};

  @override
  Future<ByteData> load(String key) async {
    loads[key] = (loads[key] ?? 0) + 1;
    if (missing.contains(key)) throw StateError('missing $key');
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(_svg)));
  }
}

void main() {
  testWidgets(
    'measured cold and warm preparation separates queue, read and decode',
    (tester) async {
      await tester.runAsync(() async {
        final catalog = ForestPictureCatalog(bundle: _SvgBundle());
        final measurements = <Map<String, int>>[];
        await catalog.prepareAvailable([
          'road.svg',
        ], onTimings: measurements.add);
        await catalog.prepareAvailable([
          'road.svg',
        ], onTimings: measurements.add);
        expect(measurements, hasLength(2));
        expect(measurements.first['misses'], 1);
        expect(measurements.first['hits'], 0);
        expect(measurements.first['decode_us'], greaterThan(0));
        expect(measurements.first['queue_us'], greaterThanOrEqualTo(0));
        expect(measurements.last['hits'], 1);
        expect(measurements.last['misses'], 0);
        expect(measurements.last['decode_us'], 0);
        catalog.dispose();
      });
    },
  );
  testWidgets(
    'one unavailable asset leaves other pictures drawable and can be retried',
    (tester) async {
      await tester.runAsync(() async {
        final bundle = _SvgBundle()..missing.add('missing.svg');
        final catalog = ForestPictureCatalog(bundle: bundle);
        final failures = await catalog.prepareAvailable([
          'road.svg',
          'missing.svg',
        ]);
        expect(failures, {'missing.svg'});
        final recorder = ui.PictureRecorder();
        expect(
          catalog.draw(
            ui.Canvas(recorder),
            'road.svg',
            const ui.Rect.fromLTWH(0, 0, 128, 128),
          ),
          isTrue,
        );
        final image = recorder.endRecording();
        image.dispose();
        bundle.missing.clear();
        expect(
          await catalog.prepareAvailable(['road.svg', 'missing.svg']),
          isEmpty,
        );
        expect(bundle.loads['road.svg'], 1);
        expect(catalog.contains('missing.svg'), isTrue);
        catalog.dispose();
      });
    },
  );
  testWidgets(
    'SVG ground shares one world transform and rotates at its centre',
    (tester) async {
      await tester.runAsync(() async {
        final catalog = ForestPictureCatalog(bundle: _SvgBundle());
        expect(await catalog.prepare(['tile.svg']), isTrue);
        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder);
        expect(
          catalog.draw(
            canvas,
            'tile.svg',
            const ui.Rect.fromLTWH(64, 64, 128, 128),
          ),
          isTrue,
        );
        expect(
          catalog.draw(
            canvas,
            'tile.svg',
            const ui.Rect.fromLTWH(192, 64, 128, 128),
            quarterTurns: 1,
          ),
          isTrue,
        );
        final picture = recorder.endRecording();
        final image = await picture.toImage(384, 256);
        final pixels = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        List<int> pixel(int x, int y) {
          final pos = (y * 384 + x) * 4;
          return [
            for (var index = 0; index < 4; index++)
              pixels.getUint8(pos + index),
          ];
        }

        expect(pixel(80, 80), [255, 0, 0, 255]);
        expect(pixel(176, 80), [0, 255, 0, 255]);
        expect(pixel(256, 80), [255, 0, 0, 255]);
        expect(pixel(256, 176), [0, 255, 0, 255]);
        image.dispose();
        picture.dispose();
        catalog.dispose();
      });
    },
  );

  testWidgets('the cache is bounded and retains overlapping scene assets', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final bundle = _SvgBundle();
      final catalog = ForestPictureCatalog(bundle: bundle, maximumPictures: 2);
      expect(await catalog.prepare(['a.svg', 'b.svg']), isTrue);
      expect(await catalog.prepare(['b.svg', 'c.svg']), isTrue);
      expect(catalog.length, 2);
      expect(catalog.contains('a.svg'), isFalse);
      expect(catalog.contains('b.svg'), isTrue);
      expect(catalog.contains('c.svg'), isTrue);
      expect(bundle.loads['b.svg'], 1);
      final old = catalog.prepare(['a.svg']);
      final newer = catalog.prepare(['c.svg']);
      expect(await old, isFalse);
      expect(await newer, isTrue);
      catalog.dispose();
      expect(catalog.length, 0);
    });
  });
}
