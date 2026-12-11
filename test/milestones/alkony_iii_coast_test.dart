import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/board_diagnostics.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/presentation/board_frame.dart';
import 'package:hajnal/features/milestones/presentation/board_metrics.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/presentation/forest_picture_catalog.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/map_artwork_theme.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'support/board_test_helpers.dart';
import 'support/osveny_fixture.dart';

void main() {
  testWidgets('camera reveal and preview reuse the complete persistent coast', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final trace = BoardDiagnostics();
    addTearDown(trace.dispose);
    final controller = WaterController(
      OsvenyMemoryStore(osvenyFixture(50)),
      diagnostics: trace,
    );
    await controller.refresh();
    final catalog = (await tester.runAsync(() => ForestCatalog.load()))!;
    final pictures = ForestPictureCatalog(maximumPictures: 128);
    addTearDown(pictures.dispose);
    await finishBoardWork(tester, () async {
      await pictures.prepareDuskMaterials();
      await catalog.prepareTemplates(catalog.artworks.keys.toSet());
      await pictures.prepare(
        catalog.artworks.values.map(
          (art) => MapArtworkTheme.dusk.groundAsset(art.ground),
        ),
      );
    }());
    final palette = ForestCatalog.fromJson(
      jsonDecode(
            File(
              'assets/artwork/milestones/dusk/catalog.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>,
    ).palette;
    final stats = <Map<String, Object?>>[];
    Future<ForestGround> paint(double focus) async {
      final camera = BoardCamera(
        viewport: const Rect.fromLTWH(0, 0, 412, 892),
        calibrationSide: 412,
        worldFocus: Offset(focus, 7.5),
        viewportFocus: const Offset(206, 379),
        projection: BoardProjection.perspective(),
        zoom: 2,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: WaterBoardView(
            controller: controller,
            onOpenCinema: () {},
            pictures: pictures,
            preparedCatalog: catalog,
            theme: MapArtworkTheme.dusk,
            requestedTheme: MapArtworkTheme.dusk,
            themePalette: palette,
            frame: BoardFrame.capture(controller, 412, camera: camera),
            onPaintStats: (_, data) => stats.add(data),
          ),
        ),
      );
      await waitForWaterBoard(tester, complete: true);
      await tester.pump();
      return tester.widget<ForestGround>(find.byType(ForestGround));
    }

    final first = await paint(3.5);
    expect(first.shoreGeometry!.pieces, hasLength(54));
    expect(first.geometry.pieces, hasLength(54));
    expect(
      first.shoreGeometry,
      same(first.geometry),
      reason: 'persistent coast and ground have one geometry owner',
    );
    BoardMetrics.enabled = true;
    addTearDown(() => BoardMetrics.enabled = false);
    BoardMetrics.reset();
    trace.startLagCapture({'appSha': 'complete-coast-camera-test'});
    expect(trace.accept('pan'), isNotNull);
    final beforeCamera = stats.length;
    final second = await paint(10.5);
    expect(second.camera, isNot(first.camera));
    expect(identical(first.shoreGeometry, second.shoreGeometry), isTrue);
    expect(identical(first.geometry, second.geometry), isTrue);
    expect(second.geometry.pieces, hasLength(54));
    expect(BoardMetrics.worldBuilds, 0);
    expect(BoardMetrics.localBuilds, 0);
    expect(BoardMetrics.contourBuilds, 0);
    expect(BoardMetrics.imagePreparations, 0);
    expect(BoardMetrics.templateBuilds, 0);
    expect(
      trace.capture.where((row) => row['stage'] == 'asset_readiness'),
      isNotEmpty,
    );
    expect(
      trace.capture.where(
        (row) =>
            row['stage'] == 'asset_request' || row['stage'] == 'decode_timings',
      ),
      isEmpty,
    );
    final cameraPictures = stats
        .skip(beforeCamera)
        .where((row) => row['phase'] == 'retained');
    expect(cameraPictures, isNotEmpty);
    for (final row in cameraPictures) {
      expect(row['surface_hit'], isTrue);
      expect(row['created'], 0);
      expect(row['disposed'], 0);
    }
    trace.stop();
    final beforePreview = stats.length;
    controller.selectType(TileType.tee);
    controller.select(const Cell(11, 7));
    final preview = await paint(10.5);
    expect(identical(first.shoreGeometry, preview.shoreGeometry), isTrue);
    expect(identical(first.geometry, preview.geometry), isFalse);
    expect(preview.geometry.pieces, hasLength(55));
    expect(
      preview.geometry.fragmentBaseIdentity,
      same(preview.shoreGeometry!.fragmentSceneIdentity),
      reason: 'preview delta must retain its actual persistent coast base',
    );
    expect(
      preview.geometry.pieces
          .singleWhere((piece) => piece.cell == const Cell(11, 7))
          .artworkId,
      controller.previewChoice!.variantId,
    );
    expect(
      stats
          .skip(beforePreview)
          .where(
            (row) => row['phase'] == 'retained' && row['surface_hit'] == false,
          ),
      isNotEmpty,
    );
    expect(controller.canRotate, isTrue);
    final initialTurns = controller.turns;
    final beforeRotate = stats.length;
    controller.rotate();
    final rotated = await paint(10.5);
    expect(controller.turns, isNot(initialTurns));
    expect(identical(first.shoreGeometry, rotated.shoreGeometry), isTrue);
    expect(rotated.geometry.pieces, hasLength(55));
    expect(
      rotated.geometry.pieces
          .singleWhere((piece) => piece.cell == const Cell(11, 7))
          .turns,
      controller.turns,
    );
    expect(
      stats
          .skip(beforeRotate)
          .where(
            (row) => row['phase'] == 'retained' && row['surface_hit'] == false,
          ),
      isNotEmpty,
    );
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });
}
