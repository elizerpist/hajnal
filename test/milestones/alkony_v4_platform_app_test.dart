import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/presentation/board_frame.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/presentation/forest_picture_catalog.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/map_artwork_theme.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:vector_graphics/vector_graphics.dart' show vg;

import 'support/board_test_helpers.dart';
import 'support/osveny_fixture.dart';

void main() {
  testWidgets('placed 2x2 train composites the platform in front in the real board', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(700, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(() async {
      await (FontLoader(
        'Roboto',
      )..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf'))).load();
    });
    final catalog = (await tester.runAsync(ForestCatalog.load))!;
    final duskPalette = ForestCatalog.fromJson(
      jsonDecode(
            File(
              'assets/artwork/milestones/dusk/catalog.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>,
    ).palette;
    final pictures = ForestPictureCatalog(maximumPictures: 128);
    addTearDown(pictures.dispose);
    final ready = await finishBoardWork(tester, () async {
      await pictures.prepareDuskMaterials();
      return pictures.prepare({
        for (final theme in MapArtworkTheme.values)
          for (final id in [
            'straight_pines',
            'straight_gorge',
            'csillagvonat_2x2',
          ])
            theme.groundAsset(catalog.artworks[id]!.ground),
      });
    }());
    expect(ready, isTrue);
    final boundary = GlobalKey();
    const heroKey = ValueKey(
      'forest-prop-assets/artwork/milestones/forest/props/csillagvonat_hero.svg-905.0-917.0',
    );
    const annexKey = ValueKey(
      'forest-prop-assets/artwork/milestones/forest/props/csillagvonat_annex.svg-964.0-875.0',
    );
    for (final perspective in [false, true]) {
      for (final theme in MapArtworkTheme.values) {
        final controller = WaterController(
          OsvenyMemoryStore(
            WaterState(
              {},
              const [
                WaterTile(
                  6,
                  5,
                  TileType.straight,
                  1,
                  variantId: 'straight_pines',
                ),
                WaterTile(
                  8,
                  6,
                  TileType.straight,
                  0,
                  variantId: 'straight_gorge',
                ),
              ],
              stations: const {
                'csillagvonat': StationState(
                  'csillagvonat',
                  Cell(6, 6),
                  2,
                  true,
                ),
              },
              perspective: perspective,
              extended: true,
              showStationCards: false,
            ),
          ),
        );
        await controller.refresh();
        final camera = BoardCamera(
          viewport: const Rect.fromLTWH(0, 0, 700, 700),
          calibrationSide: 700,
          worldFocus: const Offset(7.13, 7.17),
          viewportFocus: const Offset(350, 350),
          projection: perspective
              ? BoardProjection.perspective()
              : BoardProjection.flat(),
          zoom: 1.4,
          constrainZoomOut: false,
        );
        await tester.pumpWidget(
          MaterialApp(
            home: RepaintBoundary(
              key: boundary,
              child: WaterBoardView(
                controller: controller,
                pictures: pictures,
                onOpenCinema: () {},
                fullscreen: true,
                calibrationSide: 700,
                preparedCatalog: catalog,
                frame: BoardFrame.capture(controller, 700, camera: camera),
                theme: theme,
                requestedTheme: theme,
                themePalette: theme == MapArtworkTheme.dusk
                    ? duskPalette
                    : null,
              ),
            ),
          ),
        );
        await waitForWaterBoard(tester, complete: true);
        await tester.runAsync(vg.waitForPendingDecodes);
        await tester.pumpAndSettle();
        final hero = find.byKey(heroKey), annex = find.byKey(annexKey);
        expect(hero, findsOneWidget);
        expect(annex, findsOneWidget);
        final stack = tester.widget<Stack>(
          find.ancestor(of: hero, matching: find.byType(Stack)).first,
        );
        final heroIndex = stack.children.indexWhere(
          (child) => child.key == heroKey,
        );
        final annexIndex = stack.children.indexWhere(
          (child) => child.key == annexKey,
        );
        expect(heroIndex, greaterThanOrEqualTo(0));
        expect(
          annexIndex,
          greaterThan(heroIndex),
          reason:
              'the platform must be drawn over the train in the actual board stack',
        );
        if (Platform.environment['ALKONY_V4_VISUAL_PHASE'] != null) {
          await tester.runAsync(() async {
            final image =
                await (boundary.currentContext!.findRenderObject()!
                        as RenderRepaintBoundary)
                    .toImage();
            final png = (await image.toByteData(
              format: ui.ImageByteFormat.png,
            ))!;
            final file = File(
              'evidence/alkony-v4/after/csillagvonat-2x2-${theme.name}-${perspective ? '3d' : '2d'}.png',
            );
            await file.parent.create(recursive: true);
            await file.writeAsBytes(png.buffer.asUint8List());
            image.dispose();
          });
        }
        await tester.pumpWidget(const SizedBox());
        await controller.close();
        controller.dispose();
      }
    }
  });
}
