import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/presentation/forest_picture_catalog.dart';

class DelayedBundle extends CachingAssetBundle {
  final started = <String>[];
  final pending = <String, Completer<ByteData>>{};
  @override
  Future<ByteData> load(String key) {
    started.add(key);
    return (pending[key] = Completer<ByteData>()).future;
  }

  void release(String key) => pending[key]!.complete(
    ByteData.sublistView(
      Uint8List.fromList(
        utf8.encode(
          '<svg xmlns="http://www.w3.org/2000/svg" width="1" height="1"><rect width="1" height="1"/></svg>',
        ),
      ),
    ),
  );
  void fail(String key) => pending[key]!.completeError(StateError('missing'));
}

void main() {
  testWidgets('baseline starts all asset reads together', (tester) async {
    await tester.runAsync(() async {
      final bundle = DelayedBundle();
      final catalog = ForestPictureCatalog(bundle: bundle, scheduled: false);
      final request = catalog.prepare(['first', 'second', 'third']);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bundle.started, ['first', 'second', 'third']);
      for (final key in bundle.started) {
        bundle.release(key);
      }
      expect(await request, isTrue);
      catalog.dispose();
    });
  });
  testWidgets('a failed stale request cannot publish its error', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final bundle = DelayedBundle();
      final catalog = ForestPictureCatalog(bundle: bundle);
      final old = catalog
          .prepare(['old'])
          .then<Object>((value) => value, onError: (Object error) => error);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final next = catalog.prepare(['new']);
      bundle.fail('old');
      while (!bundle.started.contains('new')) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      bundle.release('new');
      expect(await old, isFalse);
      expect(await next, isTrue);
      catalog.dispose();
    });
  });
  testWidgets('a superseded request stops starting pending asset reads', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final bundle = DelayedBundle();
      final catalog = ForestPictureCatalog(bundle: bundle);
      final old = catalog.prepare(['first', 'second', 'third']);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bundle.started, ['first']);
      final next = catalog.prepare(['new']);
      bundle.release('first');
      while (!bundle.started.contains('new')) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(bundle.started, ['first', 'new']);
      bundle.release('new');
      expect(await old, isFalse);
      expect(await next, isTrue);
      catalog.dispose();
    });
  });
}
