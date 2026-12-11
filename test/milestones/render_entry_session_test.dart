import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/application/world_preparation_coordinator.dart';
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/presentation/board_frame.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/forest_picture_catalog.dart';
import 'package:hajnal/features/milestones/presentation/forest_world_preparer.dart';
import 'package:hajnal/features/milestones/presentation/forest_world_preparation_session.dart';
import 'package:hajnal/features/milestones/presentation/map_artwork_theme.dart';
import 'package:hajnal/features/milestones/presentation/world_scene.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart'
    show ForestGround;

import 'support/osveny_fixture.dart';
import 'support/board_test_helpers.dart';

class _RemotePictures extends ForestPictureCatalog {
  _RemotePictures(this.remote);
  final String remote;
  final started = Completer<void>();
  final release = Completer<void>();
  var requests = 0;

  @override
  Future<Set<String>?> prepareAvailable(
    Iterable<String> assets, {
    void Function(Map<String, int>)? onTimings,
    bool Function()? current,
  }) async {
    requests++;
    if (assets.contains(remote)) {
      if (!started.isCompleted) started.complete();
      await release.future;
    }
    return current?.call() == false ? null : <String>{};
  }
}

class _ThemeGateBundle extends CachingAssetBundle {
  _ThemeGateBundle(this.blocked);
  final String blocked;
  final started = Completer<void>();
  final release = Completer<void>();
  @override
  Future<ByteData> load(String key) async {
    if (key == blocked && !started.isCompleted) {
      started.complete();
      await release.future;
    }
    return rootBundle.load(key);
  }
}

class _ObservedPictures extends ForestPictureCatalog {
  _ObservedPictures(AssetBundle bundle)
    : super(bundle: bundle, maximumPictures: 128);
  final requested = <Set<String>>[];
  @override
  Future<Set<String>?> prepareAvailable(
    Iterable<String> assets, {
    void Function(Map<String, int>)? onTimings,
    bool Function()? current,
  }) {
    requested.add(assets.toSet());
    return super.prepareAvailable(
      assets,
      onTimings: onTimings,
      current: current,
    );
  }
}

void main() {
  testWidgets(
    'the session publishes initial and full scenes without a widget tree',
    (tester) async {
      await tester.runAsync(() async {
        final catalog = await ForestCatalog.load();
        final controller = WaterController(
          OsvenyMemoryStore(osvenyFixture(50)),
        );
        await controller.refresh();
        BoardFrame frameAt(Offset focus) => BoardFrame.capture(
          controller,
          412,
          camera: BoardCamera(
            viewport: const Rect.fromLTWH(0, 0, 412, 300),
            calibrationSide: 412,
            worldFocus: focus,
            viewportFocus: const Offset(206, 150),
            projection: BoardProjection.flat(),
            zoom: 2,
          ),
        );
        final firstFrame = frameAt(const Offset(4.5, 7.5));
        final world = WorldScene(
          state: firstFrame.state,
          catalog: catalog,
          preview: firstFrame.previewVariantId,
          selection: firstFrame.selection,
          selected: firstFrame.selected,
          initiallyVisible: firstFrame.visibleCells.toSet(),
          cardAssets: const {},
        );
        final initial = {
          for (final id in world.initialResources.artworks)
            catalog.artworks[id]!.ground,
        };
        final remote = world.resources.artworks
            .map((id) => catalog.artworks[id]!.ground)
            .firstWhere((asset) => !initial.contains(asset));
        final pictures = _RemotePictures(remote);
        final preparer = ForestWorldPreparer();
        final session = ForestWorldPreparationSession(
          preparer,
          waitForFrame: () async {},
          loadSvg: (_) async {},
          loadImage: (_) async {},
          loadCard: (_) async {},
          loadPalette: (_) async => null,
          loadCatalog: () async => catalog,
          invalidateCatalog: () {},
        );
        session.replaceResources(pictures);
        ForestWorldRequest request(BoardFrame frame) => ForestWorldRequest(
          frame: frame,
          theme: MapArtworkTheme.classic,
          requestedTheme: MapArtworkTheme.classic,
          scheduled: true,
          cameraRevision: 0,
          cardAssets: const {},
        );
        final completed = Completer<void>();
        session.addListener(() {
          if (session.view.resourcesComplete && !completed.isCompleted) {
            completed.complete();
          }
        });
        final loading = session.update(request(firstFrame), needsCatalog: true);
        expect(loading.status, WorldPreparationStatus.loading);
        await pictures.started.future;
        final partial = session.view;
        expect(partial.status, WorldPreparationStatus.usable);
        expect(partial.usingPartial, isTrue);
        expect(partial.scene!.geometry, world.initialResources.geometry);
        expect(partial.resourcesComplete, isFalse);
        final requestCount = pictures.requests;

        final movedFrame = frameAt(const Offset(11.5, 2.5));
        final moved = session.update(request(movedFrame), needsCatalog: true);
        expect(moved.usingPartial, isTrue);
        expect(
          moved.initiallyVisible.containsAll(movedFrame.visibleCells),
          isFalse,
          reason:
              'the renderer must retain its old image until this viewport is ready',
        );
        expect(
          pictures.requests,
          requestCount,
          reason: 'camera movement does not restart resource work',
        );
        pictures.release.complete();
        await completed.future;
        final full = session.view;
        expect(full.status, WorldPreparationStatus.complete);
        expect(full.resourcesComplete, isTrue);
        expect(full.usingPartial, isFalse);
        expect(full.scene!.geometry, world.resources.geometry);
        expect(
          partial.usingPartial,
          isTrue,
          reason: 'the published view snapshot is immutable',
        );
        session.dispose();
        preparer.dispose();
        pictures.dispose();
        await controller.close();
        controller.dispose();
      });
    },
  );

  testWidgets(
    'a requested theme suspends old-theme work in the real picture catalog',
    (tester) async {
      await tester.runAsync(() async {
        final catalog = await ForestCatalog.load();
        final controller = WaterController(
          OsvenyMemoryStore(osvenyFixture(50)),
        );
        await controller.refresh();
        final frame = BoardFrame.capture(controller, 412);
        final world = WorldScene(
          state: frame.state,
          catalog: catalog,
          preview: frame.previewVariantId,
          selection: frame.selection,
          selected: frame.selected,
          initiallyVisible: frame.visibleCells.toSet(),
          cardAssets: const {},
        );
        final blocked =
            catalog.artworks[world.initialResources.artworks.first]!.ground;
        final bundle = _ThemeGateBundle(blocked);
        final pictures = _ObservedPictures(bundle);
        final preparer = ForestWorldPreparer();
        late ForestWorldPreparationSession session;
        final complete = Completer<void>();
        ForestWorldRequest request(
          MapArtworkTheme actual,
          MapArtworkTheme requested,
        ) => ForestWorldRequest(
          frame: frame,
          theme: actual,
          requestedTheme: requested,
          scheduled: true,
          cardAssets: const {},
          cameraRevision: 0,
        );
        session = ForestWorldPreparationSession(
          preparer,
          waitForFrame: () async {},
          loadSvg: (_) async {},
          loadImage: (_) async {},
          loadCard: (_) async {},
          loadPalette: (_) async => null,
          loadCatalog: () async => catalog,
          invalidateCatalog: () {},
          onThemeReady: (theme, _) {
            session.update(request(theme, theme), needsCatalog: true);
          },
        );
        session.replaceResources(pictures);
        session.addListener(() {
          if (session.view.resourcesComplete && !complete.isCompleted) {
            complete.complete();
          }
        });
        try {
          session.update(
            request(MapArtworkTheme.classic, MapArtworkTheme.classic),
            needsCatalog: true,
          );
          await bundle.started.future;
          session.update(
            request(MapArtworkTheme.classic, MapArtworkTheme.dusk),
            needsCatalog: true,
          );
          final deadline = Stopwatch()..start();
          while (!pictures.requested.any(
                (assets) => assets.any((asset) => asset.contains('/dusk/')),
              ) &&
              deadline.elapsed < const Duration(seconds: 15)) {
            await Future<void>.delayed(const Duration(milliseconds: 25));
          }
          expect(
            pictures.requested.any(
              (assets) => assets.any((asset) => asset.contains('/dusk/')),
            ),
            isTrue,
          );
          final classicOnly = pictures.requested.where(
            (assets) =>
                assets.isNotEmpty &&
                assets.every((asset) => !asset.contains('/dusk/')),
          );
          expect(
            classicOnly,
            hasLength(1),
            reason:
                'theme and regular world preparation must not compete for the catalog generation',
          );
          bundle.release.complete();
          await complete.future.timeout(const Duration(seconds: 30));
          expect(session.view.status, WorldPreparationStatus.complete);
          expect(session.view.hasError, isFalse);
          expect(session.view.sceneReady, isTrue);
        } finally {
          session.dispose();
          preparer.dispose();
          if (!bundle.release.isCompleted) bundle.release.complete();
          await Future<void>.delayed(const Duration(milliseconds: 100));
          pictures.dispose();
          await controller.close();
          controller.dispose();
        }
      });
    },
  );

  testWidgets(
    'a moved viewport retains its published board until remote resources finish',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final catalog = (await tester.runAsync(() => ForestCatalog.load()))!;
      final controller = WaterController(OsvenyMemoryStore(osvenyFixture(50)));
      await controller.refresh();
      BoardFrame frameAt(Offset focus) => BoardFrame.capture(
        controller,
        412,
        camera: BoardCamera(
          viewport: const Rect.fromLTWH(0, 0, 412, 300),
          calibrationSide: 412,
          worldFocus: focus,
          viewportFocus: const Offset(206, 150),
          projection: BoardProjection.flat(),
          zoom: 2,
        ),
      );
      final first = frameAt(const Offset(4.5, 7.5));
      final world = WorldScene(
        state: first.state,
        catalog: catalog,
        preview: first.previewVariantId,
        selection: first.selection,
        selected: first.selected,
        initiallyVisible: first.visibleCells.toSet(),
        cardAssets: const {},
      );
      final initial = {
        for (final id in world.initialResources.artworks)
          catalog.artworks[id]!.ground,
      };
      final remote = world.resources.artworks
          .map((id) => catalog.artworks[id]!.ground)
          .firstWhere((asset) => !initial.contains(asset));
      final bundle = _ThemeGateBundle(remote);
      final pictures = _ObservedPictures(bundle);
      final preparer = ForestWorldPreparer();
      Future<void> render(BoardFrame frame) => tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: Align(
            alignment: Alignment.topLeft,
            child: WaterBoardView(
              controller: controller,
              onOpenCinema: () {},
              frame: frame,
              preparedCatalog: catalog,
              pictures: pictures,
              worldPreparer: preparer,
              fullscreen: true,
            ),
          ),
        ),
      );
      try {
        await render(first);
        await waitForWaterBoard(tester);
        final before = tester
            .widget<ForestGround>(find.byType(ForestGround))
            .geometry;
        expect(bundle.release.isCompleted, isFalse);
        final moved = frameAt(const Offset(11.5, 2.5));
        expect(world.initialVisible.containsAll(moved.visibleCells), isFalse);
        await render(moved);
        await tester.pump();
        expect(find.byKey(const Key('water-board-pending')), findsOneWidget);
        expect(find.byKey(const Key('water-board')), findsNothing);
        expect(
          tester.widget<ForestGround>(find.byType(ForestGround)).geometry,
          same(before),
          reason:
              'the prior coherent subtree is retained while this viewport is unprepared',
        );
        expect(preparer.matches(controller, MapArtworkTheme.classic), isFalse);
        bundle.release.complete();
        await waitForWaterBoard(tester);
        expect(find.byKey(const Key('water-board-pending')), findsNothing);
        expect(preparer.matches(controller, MapArtworkTheme.classic), isTrue);
      } finally {
        if (!bundle.release.isCompleted) bundle.release.complete();
        await tester.pumpWidget(const SizedBox());
        preparer.dispose();
        pictures.dispose();
        await controller.close();
        controller.dispose();
      }
    },
  );
}
