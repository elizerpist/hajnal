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

void main() {
  testWidgets(
    'station and connected road pixels across projection, DPR, zoom and modes',
    (tester) async {
      final catalog = (await tester.runAsync(() => ForestCatalog.load()))!;
      final dusk = ForestCatalog.fromJson(
        jsonDecode(
              File(
                'assets/artwork/milestones/dusk/catalog.json',
              ).readAsStringSync(),
            )
            as Map<String, dynamic>,
      );
      final ids = <String>{
        for (final name in ['holdsteg', 'lookout', 'leghajokikoto'])
          for (final n in [2, 3]) '${name}_${n}x$n',
        'straight_meadow',
      };
      await tester.runAsync(() => catalog.prepareTemplates(ids));
      final pictures = ForestPictureCatalog();
      addTearDown(pictures.dispose);
      const basicRoad = 'assets/artwork/milestones/sea/road_straight.svg';
      const basicGround = 'assets/artwork/milestones/sea/sand_base.svg';
      expect(
        await tester.runAsync(
          () => pictures.prepare({
            for (final id in ids)
              MapArtworkTheme.dusk.asset(catalog.artworks[id]!.ground),
            MapArtworkTheme.dusk.asset(basicRoad),
            MapArtworkTheme.dusk.asset(basicGround),
          }),
        ),
        isTrue,
      );
      final boundary = GlobalKey();
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const dirs = [Offset(0, -1), Offset(1, 0), Offset(0, 1), Offset(-1, 0)];
      var scenarios = 0;
      for (final id in ids.where((id) => id != 'straight_meadow')) {
        final art = catalog.artworks[id]!;
        final sourcePixels = (await tester.runAsync(() async {
          final recorder = ui.PictureRecorder();
          final canvas = Canvas(recorder);
          final extent = art.extent * 128;
          expect(
            pictures.draw(
              canvas,
              MapArtworkTheme.dusk.asset(art.ground),
              Rect.fromLTWH(0, 0, extent.toDouble(), extent.toDouble()),
            ),
            isTrue,
          );
          final picture = recorder.endRecording();
          final image = await picture.toImage(extent, extent);
          final bytes = await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          image.dispose();
          picture.dispose();
          return bytes;
        }))!;
        final gate = art.ports.firstWhere((port) => port.surface == 'earth');
        final edge = const Offset(4 * 128, 4 * 128) + gate.point;
        final direction = dirs[gate.side];
        final roadCenter = edge + direction * 64;
        final first = Cell(
          (roadCenter.dx / 128).floor(),
          (roadCenter.dy / 128).floor(),
        );
        final second = Cell(
          first.column + direction.dx.toInt(),
          first.row + direction.dy.toInt(),
        );
        for (final basic in [false, true]) {
          for (final perspective in [false, true]) {
            for (final dpr in [1.0, 2.0]) {
              for (final zoom in [1.0, 1.17]) {
                final turns = (gate.side.isEven ? 1 : 0) + (zoom == 1 ? 0 : 2);
                final roads = [
                  ForestPiece(first, 'straight_meadow', turns: turns),
                  ForestPiece(second, 'straight_meadow', turns: turns),
                ];
                final geometry = ForestBlockCache().resolve(catalog, [
                  ForestPiece(const Cell(4, 4), id),
                  if (!basic) ...roads,
                ], occupied: basic ? {first, second} : {});
                final projection = perspective
                    ? BoardProjection.perspective()
                    : BoardProjection.flat();
                final camera = BoardCamera(
                  viewport: const Rect.fromLTWH(0, 0, 420, 420),
                  calibrationSide: 420,
                  worldFocus: Offset(4 + art.extent / 2, 4 + art.extent / 2),
                  viewportFocus: const Offset(210, 210),
                  projection: projection,
                  zoom: zoom,
                );
                tester.view.devicePixelRatio = dpr;
                tester.view.physicalSize = Size(420 * dpr, 420 * dpr);
                await tester.pumpWidget(
                  MaterialApp(
                    home: RepaintBoundary(
                      key: boundary,
                      child: SizedBox.square(
                        dimension: 420,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: ColoredBox(color: dusk.palette['lake']!),
                            ),
                            Positioned.fill(
                              child: ForestGround(
                                geometry: geometry,
                                origin: const Cell(0, 0),
                                projection: projection,
                                perspective: perspective,
                                camera: camera,
                                svgPictures: pictures,
                                theme: MapArtworkTheme.dusk,
                                themePalette: dusk.palette,
                                showBackground: false,
                                basicPieces: basic
                                    ? [
                                        for (final cell in [first, second])
                                          (
                                            cell: cell,
                                            road: basicRoad,
                                            turns: turns,
                                            preview: false,
                                          ),
                                      ]
                                    : const [],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
                await tester.pump();
                await tester.runAsync(() async {
                  final image = await tester
                      .renderObject<RenderRepaintBoundary>(find.byKey(boundary))
                      .toImage(pixelRatio: dpr);
                  final pixels = (await image.toByteData(
                    format: ui.ImageByteFormat.rawRgba,
                  ))!;
                  for (final port in [
                    edge / 128,
                    (edge + direction * 128) / 128,
                  ]) {
                    final p = camera.project(port) * dpr;
                    final x = p.dx.floor(), y = p.dy.floor();
                    expect(
                      x,
                      inInclusiveRange(0, image.width - 1),
                      reason: '$id $basic $perspective $dpr $zoom',
                    );
                    expect(
                      y,
                      inInclusiveRange(0, image.height - 1),
                      reason: '$id $basic $perspective $dpr $zoom',
                    );
                    final index = (y * image.width + x) * 4;
                    expect(
                      pixels.getUint8(index),
                      greaterThanOrEqualTo(235),
                      reason: '$id $basic $perspective $dpr $zoom at $p',
                    );
                    expect(
                      pixels.getUint8(index + 1),
                      greaterThanOrEqualTo(195),
                      reason: '$id $basic $perspective $dpr $zoom at $p',
                    );
                    if (basic && port == (edge + direction * 128) / 128) {
                      expect(
                        pixels.getUint8(index + 1),
                        greaterThanOrEqualTo(218),
                        reason:
                            'Basic road–road port must keep the Basic road color',
                      );
                    }
                  }
                  final across = Offset(-direction.dy, direction.dx);
                  for (final sign in [-1, 1]) {
                    final world =
                        (edge + direction * 128 + across * (25.0 * sign)) / 128;
                    final p = camera.project(world) * dpr;
                    final x = p.dx.floor(), y = p.dy.floor();
                    final index = (y * image.width + x) * 4;
                    final waterDistance =
                        (pixels.getUint8(index) - 39).abs() +
                        (pixels.getUint8(index + 1) - 54).abs() +
                        (pixels.getUint8(index + 2) - 110).abs();
                    expect(
                      waterDistance,
                      greaterThan(60),
                      reason:
                          'joined land leaks water: $id $basic $perspective $dpr $zoom at $p',
                    );
                  }
                  final extent = art.extent * 128;
                  for (var edge = 128; edge < extent; edge += 128) {
                    for (final vertical in [true, false]) {
                      var checked = 0;
                      for (var along = 32; along < extent - 32; along += 16) {
                        final sx = vertical ? edge : along;
                        final sy = vertical ? along : edge;
                        final source = (sy * extent + sx) * 4;
                        if (sourcePixels.getUint8(source + 3) != 255) continue;
                        final sourceDistance =
                            (sourcePixels.getUint8(source) - 39).abs() +
                            (sourcePixels.getUint8(source + 1) - 54).abs() +
                            (sourcePixels.getUint8(source + 2) - 110).abs();
                        if (sourceDistance < 80) continue;
                        final p =
                            camera.project(Offset(4 + sx / 128, 4 + sy / 128)) *
                            dpr;
                        final x = p.dx.floor(), y = p.dy.floor();
                        if (x < 0 ||
                            y < 0 ||
                            x >= image.width ||
                            y >= image.height) {
                          continue;
                        }
                        final index = (y * image.width + x) * 4;
                        final distance =
                            (pixels.getUint8(index) - 39).abs() +
                            (pixels.getUint8(index + 1) - 54).abs() +
                            (pixels.getUint8(index + 2) - 110).abs();
                        expect(
                          distance,
                          greaterThan(25),
                          reason:
                              '$id interior edge=$edge along=$along vertical=$vertical $basic $perspective $dpr $zoom',
                        );
                        checked++;
                      }
                      expect(
                        checked,
                        greaterThan(2),
                        reason: '$id edge=$edge vertical=$vertical',
                      );
                    }
                  }
                  if (id == 'holdsteg_3x3' && !basic && zoom == 1.17) {
                    await Directory(
                      'evidence/alkony-iii/regression-ii',
                    ).create(recursive: true);
                    final png = (await image.toByteData(
                      format: ui.ImageByteFormat.png,
                    ))!;
                    await File(
                      'evidence/alkony-iii/regression-ii/matrix-holdsteg-${perspective ? '3d' : '2d'}-dpr${dpr.toInt()}.png',
                    ).writeAsBytes(png.buffer.asUint8List());
                  }
                  image.dispose();
                });
                scenarios++;
              }
            }
          }
        }
      }
      expect(scenarios, 96);
    },
  );
}
