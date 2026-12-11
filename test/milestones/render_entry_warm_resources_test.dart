import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/application/world_preparation_coordinator.dart';
import 'package:hajnal/features/milestones/presentation/board_frame.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/forest_picture_catalog.dart';
import 'package:hajnal/features/milestones/presentation/forest_world_preparer.dart';
import 'package:hajnal/features/milestones/presentation/forest_world_preparation_session.dart';
import 'package:hajnal/features/milestones/presentation/map_artwork_theme.dart';

import 'support/osveny_fixture.dart';

class _SvgBundle extends CachingAssetBundle {
  final reads = <String>[];
  @override
  Future<ByteData> load(String key) async {
    reads.add(key);
    return ByteData.sublistView(
      Uint8List.fromList(
        utf8.encode(
          '<svg xmlns="http://www.w3.org/2000/svg" width="1" height="1"><rect width="1" height="1"/></svg>',
        ),
      ),
    );
  }
}

class _MutableStore extends OsvenyMemoryStore {
  _MutableStore(this.value) : super(value);
  WaterState value;
  @override
  Future<WaterState> load() async => value;
}

class _ObservedPictures extends ForestPictureCatalog {
  _ObservedPictures() : super(maximumPictures: 128);
  var requests = 0;
  @override
  Future<Set<String>?> prepareAvailable(
    Iterable<String> assets, {
    void Function(Map<String, int>)? onTimings,
    bool Function()? current,
  }) {
    requests++;
    return super.prepareAvailable(
      assets,
      onTimings: onTimings,
      current: current,
    );
  }
}

void main() {
  testWidgets('a fully cached picture request needs no event turn', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final bundle = _SvgBundle();
      final pictures = ForestPictureCatalog(bundle: bundle);
      try {
        expect(await pictures.prepare(['one', 'two', 'three']), isTrue);
        final events = <String>[];
        Timer.run(() => events.add('event'));
        Map<String, int>? timings;
        expect(
          await pictures.prepareAvailable([
            'one',
            'two',
            'three',
          ], onTimings: (value) => timings = value),
          isEmpty,
        );
        expect(events, isEmpty, reason: 'cache hits are not scheduling jobs');
        expect(bundle.reads, ['one', 'two', 'three']);
        expect(timings!['hits'], 3);
        expect(timings!['misses'], 0);
        await Future<void>.delayed(Duration.zero);
      } finally {
        pictures.dispose();
      }
    });
  });

  testWidgets('cached templates do not consume scheduled event turns', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final catalog = await ForestCatalog.load();
      final ids = catalog.artworks.keys.take(3).toSet();
      await catalog.prepareTemplates(ids);
      final preparer = ForestWorldPreparer();
      try {
        final events = <String>[];
        Timer.run(() => events.add('event'));
        await preparer.prepareTemplates(
          catalog,
          ids,
          scheduled: true,
          current: () => true,
        );
        expect(events, isEmpty, reason: 'loaded archives need no work item');
        await Future<void>.delayed(Duration.zero);
      } finally {
        preparer.dispose();
      }
    });
  });

  testWidgets('a complete resource intent is reused for a new world revision', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final catalog = await ForestCatalog.load();
      final store = _MutableStore(osvenyFixture(8));
      final controller = WaterController(store);
      await controller.refresh();
      final pictures = _ObservedPictures();
      final preparer = ForestWorldPreparer();
      ForestPictureCatalog? replacement;
      var frameWaits = 0;
      final extras = <String>[];
      final session = ForestWorldPreparationSession(
        preparer,
        waitForFrame: () async => frameWaits++,
        loadSvg: (asset) async => extras.add('svg:$asset'),
        loadImage: (asset) async => extras.add('image:$asset'),
        loadCard: (asset) async => extras.add('card:$asset'),
        loadPalette: (_) async => null,
        loadCatalog: () async => catalog,
        invalidateCatalog: () {},
      );
      session.replaceResources(pictures);
      ForestWorldRequest request() => ForestWorldRequest(
        frame: BoardFrame.capture(controller, 412),
        theme: MapArtworkTheme.classic,
        requestedTheme: MapArtworkTheme.classic,
        scheduled: true,
        cameraRevision: 0,
        cardAssets: const {},
      );
      Future<void> complete() async {
        if (session.view.resourcesComplete) return;
        final done = Completer<void>();
        void changed() {
          if (session.view.resourcesComplete && !done.isCompleted) {
            done.complete();
          }
        }

        session.addListener(changed);
        try {
          await done.future.timeout(const Duration(seconds: 30));
        } finally {
          session.removeListener(changed);
        }
      }

      try {
        session.update(request(), needsCatalog: true);
        await complete();
        final oldScene = session.view.scene!;
        final oldRequests = pictures.requests;
        final oldFrameWaits = frameWaits;
        final oldExtras = extras.length;
        expect(oldExtras, greaterThan(0));
        final initialUniqueExtras = extras.toSet().length;
        store.value = store.value.copyWith(
          revision: 1,
          tiles: [
            ...store.value.tiles,
            const WaterTile(
              13,
              13,
              TileType.straight,
              0,
              variantId: 'straight_meadow',
            ),
          ],
        );
        await controller.refresh();
        final updated = session.update(request(), needsCatalog: true);
        expect(updated.scene!.artworks, oldScene.artworks);
        expect(updated.status, WorldPreparationStatus.complete);
        expect(updated.resourcesComplete, isTrue);
        expect(updated.sceneReady, isTrue);
        await Future<void>.delayed(Duration.zero);
        expect(pictures.requests, oldRequests);
        expect(frameWaits, oldFrameWaits);
        expect(extras.length, oldExtras);

        store.value = store.value.copyWith(
          revision: 2,
          stations: {
            ...store.value.stations,
            'viharkertesz': const StationState(
              'viharkertesz',
              Cell(10, 4),
              1,
              true,
            ),
          },
        );
        await controller.refresh();
        final missing = session.update(request(), needsCatalog: true);
        expect(missing.status, WorldPreparationStatus.loading);
        expect(missing.resourcesComplete, isFalse);
        await complete();
        expect(pictures.requests, greaterThan(oldRequests));
        expect(extras.length, greaterThan(oldExtras));
        expect(
          {'initial/full': oldExtras, 'changed intent': extras.length},
          {
            'initial/full': initialUniqueExtras,
            'changed intent': extras.toSet().length,
          },
          reason:
              'each keyed extra is prepared once across ready scene intents',
        );
        expect(session.view.scene!.artworks, contains('viharkertesz_1x1'));
        final completeExtras = extras.toSet();
        for (final reset in ['retry', 'cancel', 'resources']) {
          final before = extras.length;
          switch (reset) {
            case 'retry':
              session.retry();
            case 'cancel':
              session.cancel();
              session.update(request(), needsCatalog: true);
            case 'resources':
              replacement = _ObservedPictures();
              session.replaceResources(replacement);
              session.update(request(), needsCatalog: true);
          }
          await complete();
          final preparedAgain = extras.skip(before).toList();
          expect(
            preparedAgain.toSet(),
            completeExtras,
            reason: '$reset invalidates the prior resource proof',
          );
          expect(
            preparedAgain.length,
            completeExtras.length,
            reason: '$reset still prepares each keyed job only once',
          );
        }
      } finally {
        session.dispose();
        preparer.dispose();
        pictures.dispose();
        replacement?.dispose();
        await controller.close();
        controller.dispose();
      }
    });
  });
}
