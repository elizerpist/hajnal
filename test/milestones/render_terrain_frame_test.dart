import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/water_view_data.dart';
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/presentation/forest_picture_catalog.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/map_artwork_theme.dart';

void main() {
  test('prepared frame owns visibility and classic walls before paint', () {
    final source = File(
      'lib/features/milestones/presentation/forest_terrain.dart',
    ).readAsStringSync();
    final painter = source.substring(source.indexOf('class _ForestPainter'));
    final paint = painter.substring(
      painter.indexOf('void paint('),
      painter.indexOf('bool shouldRepaint('),
    );
    expect(source.contains('class _ForestPaintFrame'), isTrue);
    expect(painter, contains('if (usePreparedFrame)'));
    expect(paint, contains('_preparedFrame ?? _prepareFrame()'));
    for (final work in [
      'visiblePieces.resolve(',
      'geometry.fragments.where(',
      'final walls = Path()',
      'final highlights = Path()',
      '_preparePortOverlay(',
      '.meadow(',
    ]) {
      expect(paint, isNot(contains(work)), reason: work);
    }
  });
  test('basic classic underlay prepares its path before paint', () {
    final source = File(
      'lib/features/milestones/presentation/water_board_view.dart',
    ).readAsStringSync();
    final shore = source.substring(source.indexOf('class _ShorePainter'));
    final paint = shore.substring(
      shore.indexOf('void paint('),
      shore.indexOf('void _paintCinema('),
    );
    expect(shore.contains('if (usePreparedFrame)'), isTrue);
    expect(paint.contains('_preparedWalls ?? _prepareWalls()'), isTrue);
    for (final forbidden in [
      'Path()',
      'for (',
      'computeMetrics(',
      '_paintCinema(',
    ]) {
      expect(paint.contains(forbidden), isFalse, reason: forbidden);
    }
  });
  testWidgets('prepared classic frame preserves pixels on fractional cameras', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(340, 340);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const pieces = [
      ForestPiece(Cell(3, 4), 'garden_cinema_3x3'),
      ForestPiece(Cell(6, 4), 'vampirkastely_3x3'),
      ForestPiece(Cell(9, 4), 'holdsteg_3x3'),
      ForestPiece(Cell(4, 7), 'straight_meadow'),
      ForestPiece(Cell(5, 7), 'curve_meadow'),
    ];
    final catalog = (await tester.runAsync(() => ForestCatalog.load()))!;
    await tester.runAsync(
      () => catalog.prepareTemplates(
        pieces.map((piece) => piece.artworkId).toSet(),
      ),
    );
    final geometry = ForestBlockCache().resolve(catalog, pieces);
    final pictures = ForestPictureCatalog();
    addTearDown(pictures.dispose);
    await tester.runAsync(
      () => pictures.prepare(
        forestAssetsFor(catalog, pieces.map((piece) => piece.artworkId)).svg,
      ),
    );
    for (final (perspective, zoom, focus) in [
      (true, .75, const Offset(6.31, 5.57)),
      (true, 1.17, const Offset(9.19, 5.27)),
      (true, 2.0, const Offset(5.43, 7.19)),
      (false, .75, const Offset(6.31, 5.57)),
    ]) {
      final projection = perspective
          ? BoardProjection.perspective()
          : BoardProjection.flat();
      final camera = BoardCamera(
        viewport: const Rect.fromLTWH(0, 0, 340, 340),
        calibrationSide: 340,
        worldFocus: focus,
        viewportFocus: const Offset(170.19, 170.37),
        projection: projection,
        zoom: zoom,
        constrainZoomOut: false,
      );
      final reports = <Map<String, Object?>>[];
      Future<Uint8List> capture(bool prepared) async {
        await tester.pumpWidget(
          MaterialApp(
            home: RepaintBoundary(
              key: const ValueKey('frame-pixels'),
              child: ForestGround(
                key: ValueKey(prepared),
                geometry: geometry,
                origin: const Cell(3, 4),
                projection: projection,
                perspective: perspective,
                camera: camera,
                svgPictures: pictures,
                usePreparedTerrain: prepared,
                onPaintStats: reports.add,
              ),
            ),
          ),
        );
        await tester.pump();
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('frame-pixels')),
        );
        return (await tester.runAsync(() async {
          final image = await boundary.toImage();
          final bytes = await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          image.dispose();
          return bytes!.buffer.asUint8List();
        }))!;
      }

      final old = await capture(false);
      reports.clear();
      final prepared = await capture(true);
      expect(tester.takeException(), isNull);
      expect(
        listEquals(old, prepared),
        isTrue,
        reason: 'Classic camera perspective=$perspective zoom=$zoom',
      );
      expect(
        reports.any((r) => r['frame_preparation'] == 'before_paint'),
        isTrue,
      );
    }
  });
  testWidgets('offscreen 2D land keeps the visible enlarged shore rim', (
    tester,
  ) async {
    final catalog = (await tester.runAsync(() => ForestCatalog.load()))!;
    await tester.runAsync(() => catalog.prepareTemplates({'straight_meadow'}));
    final geometry = ForestBlockCache().resolve(catalog, const [
      ForestPiece(Cell(0, 0), 'straight_meadow'),
    ]);
    final pictures = ForestPictureCatalog();
    addTearDown(pictures.dispose);
    await tester.runAsync(pictures.prepareDuskMaterials);
    final bounds = geometry.land.getBounds();
    final projection = BoardProjection.flat();
    const side = 1200.0;
    const zoom = 2.0;
    final camera = BoardCamera(
      viewport: const Rect.fromLTWH(0, 0, 1200, 800),
      calibrationSide: side,
      worldFocus: Offset(
        bounds.right / 128 + (600 + 6) / (side * zoom / 7),
        bounds.center.dy / 128,
      ),
      viewportFocus: const Offset(600, 400),
      projection: projection,
      zoom: zoom,
      constrainZoomOut: false,
    );
    expect(
      camera.project(Offset(bounds.right / 128, bounds.center.dy / 128)).dx,
      closeTo(-6, .00001),
    );
    final vertices = <int>[];
    for (final prepared in [false, true]) {
      await tester.pumpWidget(
        MaterialApp(
          home: ForestGround(
            key: ValueKey(prepared),
            geometry: geometry,
            origin: const Cell(0, 0),
            projection: projection,
            perspective: false,
            camera: camera,
            theme: MapArtworkTheme.dusk,
            svgPictures: pictures,
            usePreparedTerrain: prepared,
            onPaintStats: (stats) =>
                vertices.add(stats['shore_vertices'] as int),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(
        vertices.last,
        greaterThan(0),
        reason: 'rim must enter viewport; prepared=$prepared',
      );
    }
  });
}
