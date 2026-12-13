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
  test(
    'new camera priority reuses running work but never publishes a stale map',
    () async {
      final pending = Completer<RasterImage>();
      final calls = <String>[];
      var publications = 0;
      final cache = RasterAssetCache(
        (key) {
          calls.add(key);
          return key == 'old' ? pending.future : tinyImage();
        },
        () => publications++,
        maximumBytes: 256,
      );
      final old = cache.prepare({'old', 'obsolete'});
      await Future<void>.delayed(Duration.zero);
      final newer = cache.prepare({'new'});
      pending.complete(await tinyImage());
      await Future.wait([old, newer]);
      expect(calls, ['old', 'new']);
      expect(publications, 1);
      expect(cache.staleResponses, 1);
      expect(cache['old'], isNull);
      cache.dispose();
    },
  );

  test(
    'published frame remains pinned during replacement and memory pressure',
    () async {
      final cache = RasterAssetCache(
        (_) => tinyImage(),
        () {},
        maximumBytes: 192,
      );
      await cache.prepare({'shown'});
      await cache.prepare({'next', 'prefetch'}, protected: {'shown', 'next'});
      cache.trim();
      expect(cache['shown'], isNotNull);
      expect(cache['next'], isNotNull);
      expect(cache['prefetch'], isNull);
      expect(cache.bytes, 128);
      cache.protect({'next'});
      cache.trim();
      expect(cache['shown'], isNull);
      expect(cache.bytes, 64);
      expect(cache.peakBytes, lessThanOrEqualTo(cache.maximumBytes));
      cache.dispose();
      cache.dispose();
    },
  );
  test(
    'estimated bytes are reserved before loading and shrinking evicts',
    () async {
      late RasterAssetCache cache;
      final loads = <String>[];
      cache = RasterAssetCache(
        (key) async {
          loads.add(key);
          expect(cache.reservedBytes, 64);
          expect(
            cache.bytes + cache.reservedBytes,
            lessThanOrEqualTo(cache.maximumBytes),
          );
          expect(cache.peakBytes, greaterThanOrEqualTo(cache.bytes + 64));
          return tinyImage();
        },
        () {},
        maximumBytes: 128,
        estimateBytes: (_) => 64,
      );
      await cache.prepare({'a', 'b'});
      await cache.prepare({'b', 'c'});
      expect(loads, ['a', 'b', 'c']);
      await expectLater(cache.prepare({'a', 'b', 'c'}), throwsStateError);
      expect(loads, ['a', 'b', 'c']); // No fourth native image was created.
      expect(cache['a'], isNull);
      cache.protect({'c'});
      cache.maximumBytes = 64;
      expect(cache.bytes, 64);
      expect(cache['b'], isNull);
      expect(cache.reservedBytes, 0);
      cache.dispose();
    },
  );
  test(
    'discardable excess is skipped before decoding and size mismatch is released',
    () async {
      final loads = <String>[];
      final cache = RasterAssetCache(
        (key) async {
          loads.add(key);
          return tinyImage();
        },
        () {},
        maximumBytes: 64,
        estimateBytes: (_) => 64,
      );
      await cache.prepare({'shown'});
      await cache.prepare({'shown', 'extra'}, protected: {'shown'});
      expect(loads, ['shown']);
      expect(cache.queueLength, 0);
      expect(cache.peakBytes, 64);
      cache.dispose();
      late _TrackedRasterImage bad;
      final mismatch = RasterAssetCache(
        (_) async {
          final image = await tinyImage();
          return bad = _TrackedRasterImage(image.image);
        },
        () {},
        maximumBytes: 128,
        estimateBytes: (_) => 32,
      );
      await expectLater(mismatch.prepare({'bad'}), throwsStateError);
      expect(mismatch.bytes, 0);
      expect(mismatch.reservedBytes, 0);
      expect(mismatch.peakBytes, 64);
      expect(bad.disposals, 1);
      mismatch.dispose();
      expect(bad.disposals, 1);
    },
  );

  test('pressure cancels discardable queued and running prediction', () async {
    final pending = Completer<RasterImage>();
    final started = Completer<void>();
    final loads = <String>[];
    final cache = RasterAssetCache(
      (key) {
        loads.add(key);
        if (key == 'optional') {
          started.complete();
          return pending.future;
        }
        return tinyImage();
      },
      () {},
      maximumBytes: 256,
      estimateBytes: (_) => 64,
    );
    await cache.prepare({'shown'});
    final preparing = cache.prepare(
      {'shown', 'optional', 'after'},
      protected: {'shown'},
    );
    await started.future;
    cache.trim();
    pending.complete(await tinyImage());
    await preparing;
    expect(loads, ['shown', 'optional']);
    expect(cache['optional'], isNull);
    expect(cache.queueLength, 0);
    expect(cache.bytes, 64);
    cache.dispose();
  });
}

class _TrackedRasterImage extends RasterImage {
  _TrackedRasterImage(super.image);
  int disposals = 0;
  @override
  void dispose() {
    disposals++;
    super.dispose();
  }
}
