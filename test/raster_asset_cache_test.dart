import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/raster_asset_cache.dart';
import 'package:hajnal/core/raster_image.dart';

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
