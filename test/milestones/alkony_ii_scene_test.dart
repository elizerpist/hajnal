import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/water_view_data.dart';
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/presentation/forest_picture_catalog.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/map_artwork_theme.dart';
import 'support/board_test_helpers.dart';

void main() {
  testWidgets('Holdsteg internal land fragments reproduce and remove the seam', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(700, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final catalog = (await tester.runAsync(() => ForestCatalog.load()))!;
    const pieces = [
      ForestPiece(Cell(3, 3), 'holdsteg_3x3'),
      ForestPiece(Cell(3, 2), 'straight_meadow', turns: 1),
      ForestPiece(Cell(3, 1), 'straight_meadow', turns: 1),
    ];
    await tester.runAsync(
      () => catalog.prepareTemplates(pieces.map((p) => p.artworkId).toSet()),
    );
    final geometry = ForestBlockCache().resolve(catalog, pieces);
    final dusk = ForestCatalog.fromJson(
      jsonDecode(
            File(
              'assets/artwork/milestones/dusk/catalog.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>,
    );
    final projection = BoardProjection.flat();
    final camera = BoardCamera(
      viewport: const Rect.fromLTWH(0, 0, 700, 700),
      calibrationSide: 700,
      worldFocus: const Offset(4.5, 3.5),
      viewportFocus: const Offset(350, 350),
      projection: projection,
      zoom: 1.17,
    );
    final emptyPictures = ForestPictureCatalog();
    addTearDown(emptyPictures.dispose);
    final boundary = GlobalKey();
    final images = <MapArtworkTheme, List<int>>{};
    for (final theme in MapArtworkTheme.values) {
      await tester.pumpWidget(
        MaterialApp(
          home: RepaintBoundary(
            key: boundary,
            child: SizedBox.square(
              dimension: 700,
              child: ForestGround(
                geometry: geometry,
                origin: const Cell(0, 0),
                projection: projection,
                perspective: false,
                camera: camera,
                svgPictures: emptyPictures,
                theme: theme,
                themePalette: dusk.palette,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(() async {
        final image = await tester
            .renderObject<RenderRepaintBoundary>(find.byKey(boundary))
            .toImage();
        images[theme] = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!.buffer.asUint8List().toList();
        await Directory(
          'evidence/alkony-iii/regression-ii',
        ).create(recursive: true);
        await File(
          'evidence/alkony-iii/regression-ii/holdsteg-land-${theme == MapArtworkTheme.classic ? 'aa-before' : 'after'}.png',
        ).writeAsBytes(
          (await image.toByteData(
            format: ui.ImageByteFormat.png,
          ))!.buffer.asUint8List(),
        );
        image.dispose();
      });
    }
    final before = images[MapArtworkTheme.classic]!;
    final after = images[MapArtworkTheme.dusk]!;
    var corrected = 0;
    for (final x in [4.0, 5.0]) {
      for (var y = 3.2; y < 5.8; y += .05) {
        final p = camera.project(Offset(x, y));
        final i = (p.dy.floor() * 700 + p.dx.floor()) * 4;
        if (after[i] == 133 &&
            after[i + 1] == 143 &&
            after[i + 2] == 93 &&
            before[i + 2] > after[i + 2] + 15) {
          corrected++;
        }
      }
    }
    expect(
      corrected,
      greaterThan(5),
      reason:
          'internal retained land edges must reproduce the water-colored seam before the fix',
    );
  });
  testWidgets('adjacent SVG pictures without retained terrain', (tester) async {
    final pictures = ForestPictureCatalog();
    addTearDown(pictures.dispose);
    const road = 'assets/artwork/milestones/dusk/tiles/straight_meadow.svg';
    const station =
        'assets/artwork/milestones/dusk/stations/holdsteg_3x3_ground.svg';
    await tester.runAsync(() async {
      expect(await pictures.prepare({road, station}), isTrue);
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawColor(const Color(0xff27366e), BlendMode.src);
      canvas.scale(1.17);
      pictures.draw(
        canvas,
        road,
        const Rect.fromLTWH(0, 0, 128, 128),
        quarterTurns: 1,
      );
      pictures.draw(
        canvas,
        road,
        const Rect.fromLTWH(0, 128, 128, 128),
        quarterTurns: 1,
      );
      pictures.draw(canvas, station, const Rect.fromLTWH(0, 256, 384, 384));
      final picture = recorder.endRecording();
      final image = await picture.toImage(450, 750);
      await Directory(
        'evidence/alkony-iii/regression-ii',
      ).create(recursive: true);
      await File(
        'evidence/alkony-iii/regression-ii/svg-only-joined.png',
      ).writeAsBytes(
        (await image.toByteData(
          format: ui.ImageByteFormat.png,
        ))!.buffer.asUint8List(),
      );
      image.dispose();
      picture.dispose();
    });
  });
  testWidgets('Alkony II same-camera scenes share one async zone', (
    tester,
  ) async {
    for (final perspective in [false, true]) {
      tester.view.physicalSize = const Size(700, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final catalog = await tester.runAsync(() => ForestCatalog.load());
      expect(catalog, isNotNull);
      const pieces = [
        ForestPiece(Cell(3, 3), 'holdsteg_3x3'),
        ForestPiece(Cell(3, 2), 'straight_meadow', turns: 1),
        ForestPiece(Cell(3, 1), 'straight_meadow', turns: 1),
      ];
      await tester.runAsync(
        () => catalog!.prepareTemplates(pieces.map((p) => p.artworkId).toSet()),
      );
      final geometry = ForestBlockCache().resolve(catalog!, pieces);
      expect(geometry.fragments, isNotEmpty);
      final projection = perspective
          ? BoardProjection.perspective()
          : BoardProjection.flat();
      final camera = BoardCamera(
        viewport: const Rect.fromLTWH(0, 0, 700, 700),
        calibrationSide: 700,
        worldFocus: const Offset(4.5, 3.5),
        viewportFocus: const Offset(350, 350),
        projection: projection,
        zoom: 1.17,
      );
      final duskCatalog = ForestCatalog.fromJson(
        jsonDecode(
              File(
                'assets/artwork/milestones/dusk/catalog.json',
              ).readAsStringSync(),
            )
            as Map<String, dynamic>,
      );
      final pictures = ForestPictureCatalog();
      final prepared = await finishBoardWork(tester, () async {
        await pictures.prepareDuskMaterials();
        return pictures.prepare({
          for (final theme in MapArtworkTheme.values)
            for (final piece in pieces)
              theme.groundAsset(catalog.artworks[piece.artworkId]!.ground),
        });
      }());
      expect(prepared, isTrue);
      final boundary = GlobalKey();
      for (final theme in MapArtworkTheme.values) {
        await tester.pumpWidget(
          MaterialApp(
            home: RepaintBoundary(
              key: boundary,
              child: SizedBox.square(
                dimension: 700,
                child: ForestGround(
                  geometry: geometry,
                  origin: const Cell(0, 0),
                  projection: projection,
                  perspective: perspective,
                  camera: camera,
                  svgPictures: pictures,
                  theme: theme,
                  themePalette: theme == MapArtworkTheme.dusk
                      ? duskCatalog.palette
                      : catalog.palette,
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.runAsync(() async {
          final image = await tester
              .renderObject<RenderRepaintBoundary>(find.byKey(boundary))
              .toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await Directory(
            'evidence/alkony-iii/regression-ii',
          ).create(recursive: true);
          await File(
            'evidence/alkony-iii/regression-ii/${perspective ? '3d' : '2d'}-${theme.name}.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          if (theme == MapArtworkTheme.dusk) {
            final rgba = (await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            ))!;
            if (!perspective) {
              final ground = (174 * image.width + 210) * 4;
              expect(
                rgba.getUint8(ground + 2),
                lessThan(110),
                reason:
                    'joined land must not leak the lake across the cell edge',
              );
              final openWater = (390 * image.width + 420) * 4;
              expect(
                [
                  rgba.getUint8(openWater),
                  rgba.getUint8(openWater + 1),
                  rgba.getUint8(openWater + 2),
                ],
                [134, 166, 176],
                reason: 'the open inlet must remain water',
              );
            }
            if (perspective) {
              final wallColors = <int>{};
              for (final y in [522, 524, 526, 528]) {
                final offset = (y * image.width + 330) * 4;
                wallColors.add(
                  rgba.getUint8(offset) << 16 |
                      rgba.getUint8(offset + 1) << 8 |
                      rgba.getUint8(offset + 2),
                );
              }
              expect(
                wallColors.length,
                greaterThan(2),
                reason: 'the dusk cliff must have a vertical gradient',
              );
              final gap = (525 * image.width + 296) * 4;
              expect(
                rgba.getUint8(gap + 1),
                lessThan(150),
                reason: 'the water must not show through a joined cliff face',
              );
            }
            for (final y in [2.0, 3.0]) {
              final point = camera.project(Offset(3.5, y));
              final offset =
                  (point.dy.floor() * image.width + point.dx.floor()) * 4;
              expect(
                rgba.getUint8(offset),
                greaterThanOrEqualTo(245),
                reason: 'port red at $point',
              );
              expect(
                rgba.getUint8(offset + 1),
                greaterThanOrEqualTo(205),
                reason: 'port green at $point',
              );
            }
          }
          image.dispose();
        });
      }
      await tester.pumpWidget(const SizedBox());
      pictures.dispose();
    }
  });
}
