import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/presentation/board_frame.dart';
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
    final controller = WaterController(OsvenyMemoryStore(osvenyFixture(50)));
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
      await waitForWaterBoard(tester);
      await tester.pump();
      return tester.widget<ForestGround>(find.byType(ForestGround));
    }

    final first = await paint(3.5);
    expect(first.shoreGeometry!.pieces, hasLength(54));
    final visibleBefore = first.geometry.pieces.length;
    final second = await paint(10.5);
    expect(identical(first.shoreGeometry, second.shoreGeometry), isTrue);
    expect(second.geometry.pieces.length, greaterThan(visibleBefore));
    expect(
      stats.lastWhere((row) => row['phase'] == 'retained')['surface_hit'],
      isTrue,
    );
    controller.select(const Cell(11, 7));
    final preview = await paint(10.5);
    expect(identical(first.shoreGeometry, preview.shoreGeometry), isTrue);
    expect(
      stats.lastWhere((row) => row['phase'] == 'retained')['surface_hit'],
      isTrue,
    );
    controller.rotate();
    final rotated = await paint(10.5);
    expect(identical(first.shoreGeometry, rotated.shoreGeometry), isTrue);
    expect(
      stats.lastWhere((row) => row['phase'] == 'retained')['surface_hit'],
      isTrue,
    );
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });
}
