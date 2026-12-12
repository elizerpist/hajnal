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

bool _roadAt(Uint8List pixels, int width, Offset p, MapArtworkTheme theme) {
  final x = p.dx.floor(), y = p.dy.floor();
  final i = (y * width + x) * 4;
  if (x < 0 || x >= width || y < 0 || i + 3 >= pixels.length) return false;
  final colors = theme == MapArtworkTheme.classic
      ? [(243, 223, 178), (249, 232, 191)]
      : [(255, 215, 141), (229, 182, 139)];
  return colors.any(
    (c) =>
        (pixels[i] - c.$1).abs() <= 48 &&
        (pixels[i + 1] - c.$2).abs() <= 48 &&
        (pixels[i + 2] - c.$3).abs() <= 48 &&
        pixels[i + 3] == 255,
  );
}

bool _dryAt(Uint8List pixels, int width, Offset p) {
  final x = p.dx.floor(), y = p.dy.floor();
  final i = (y * width + x) * 4;
  if (x < 0 || x >= width || y < 0 || i + 3 >= pixels.length) return false;
  final red = pixels[i], green = pixels[i + 1], blue = pixels[i + 2];
  return !(blue > red + 12 && blue > green + 7);
}

void main() {
  testWidgets(
    'new stations render and join four roads in both themes and projections',
    (tester) async {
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
      final palette = ForestCatalog.fromJson(
        jsonDecode(
              File(
                'assets/artwork/milestones/dusk/catalog.json',
              ).readAsStringSync(),
            )
            as Map<String, dynamic>,
      ).palette;
      final pictures = ForestPictureCatalog(maximumPictures: 128);
      addTearDown(pictures.dispose);
      const keys = ['forditott_obszervatorium', 'csillagvonat'];
      final ids = [
        for (final key in keys)
          for (final n in [1, 2, 3]) '${key}_${n}x$n',
      ];
      for (final id in ids) {
        expect(catalog.artworks[id], isNotNull, reason: 'missing $id');
      }
      final prepared = await finishBoardWork(tester, () async {
        await pictures.prepareDuskMaterials();
        return pictures.prepare({
          for (final theme in MapArtworkTheme.values) ...{
            theme.groundAsset(catalog.artworks['straight_meadow']!.ground),
            for (final id in ids)
              theme.groundAsset(catalog.artworks[id]!.ground),
          },
        });
      }());
      expect(prepared, isTrue);

      const origin = Cell(6, 6);
      final boundary = GlobalKey();
      for (final station in keys) {
        for (final extent in [1, 2, 3]) {
          final gateOffset = extent == 1 ? 0 : extent - 1;
          final tiles = <WaterTile>[
            const WaterTile(
              6,
              5,
              TileType.straight,
              1,
              variantId: 'straight_meadow',
            ),
            WaterTile(
              6 + extent,
              6,
              TileType.straight,
              0,
              variantId: 'straight_meadow',
            ),
            WaterTile(
              6 + gateOffset,
              6 + extent,
              TileType.straight,
              1,
              variantId: 'straight_meadow',
            ),
            WaterTile(
              5,
              6 + gateOffset,
              TileType.straight,
              0,
              variantId: 'straight_meadow',
            ),
          ];
          final edges = <Offset>[
            const Offset(6.5, 6),
            Offset(6.0 + extent, 6.5),
            Offset(6.5 + gateOffset, 6.0 + extent),
            Offset(6, 6.5 + gateOffset),
          ];
          for (final perspective in [false, true]) {
            final controller = WaterController(
              OsvenyMemoryStore(
                WaterState(
                  {},
                  tiles,
                  stations: {
                    station: StationState(station, origin, extent, true),
                  },
                  perspective: perspective,
                  extended: true,
                  showStationCards: false,
                ),
              ),
            );
            await controller.refresh();
            final projection = perspective
                ? BoardProjection.perspective()
                : BoardProjection.flat();
            final camera = BoardCamera(
              viewport: const Rect.fromLTWH(0, 0, 700, 700),
              calibrationSide: 700,
              worldFocus: Offset(6 + extent / 2, 6 + extent / 2),
              viewportFocus: const Offset(350, 350),
              projection: projection,
              zoom: 1.4,
              constrainZoomOut: false,
            );
            for (final theme in MapArtworkTheme.values) {
              final draws = <ForestDraw>[];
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
                      frame: BoardFrame.capture(
                        controller,
                        700,
                        camera: camera,
                      ),
                      theme: theme,
                      requestedTheme: theme,
                      themePalette: theme == MapArtworkTheme.dusk
                          ? palette
                          : null,
                      onDrawn: (_, items) => draws.addAll(items),
                    ),
                  ),
                ),
              );
              await waitForWaterBoard(tester, complete: true);
              await tester.runAsync(vg.waitForPendingDecodes);
              await tester.pumpAndSettle();
              final label =
                  '$station ${extent}x$extent ${theme.name} ${perspective ? '3d' : '2d'}';
              expect(
                draws.any(
                  (d) => d.kind == 'station' && d.cell == origin && !d.preview,
                ),
                isTrue,
                reason: label,
              );
              expect(
                draws
                    .where((d) => d.kind == 'road' && !d.preview)
                    .map((d) => d.cell)
                    .toSet(),
                containsAll(tiles.map((t) => Cell(t.column, t.row))),
                reason: label,
              );
              final capture = (await tester.runAsync(() async {
                final image =
                    await (boundary.currentContext!.findRenderObject()!
                            as RenderRepaintBoundary)
                        .toImage();
                final bytes = (await image.toByteData(
                  format: ui.ImageByteFormat.rawRgba,
                ))!;
                if (Platform.environment['CSILLAG_CAPTURE'] == '1') {
                  final png = (await image.toByteData(
                    format: ui.ImageByteFormat.png,
                  ))!;
                  final output = File(
                    'evidence/csillag-allomasok/$station-${extent}x$extent-${theme.name}-${perspective ? '3d' : '2d'}.png',
                  );
                  await output.parent.create(recursive: true);
                  await output.writeAsBytes(png.buffer.asUint8List());
                }
                final result = (
                  Uint8List.fromList(bytes.buffer.asUint8List()),
                  image.width,
                );
                image.dispose();
                return result;
              }))!;
              for (var side = 0; side < edges.length; side++) {
                // In 1x1 the station's name badge covers the south gate.
                // Its hidden underlying pixels cannot be judged from an app capture.
                if (extent == 1 && side == 2) continue;
                final edge = edges[side];
                final center = camera.project(edge);
                final across = side.isEven
                    ? const Offset(.1, 0)
                    : const Offset(0, .1);
                final delta = camera.project(edge + across) - center;
                final normal = delta / delta.distance;
                final samples = [
                  for (final n in [-2, -1, 0, 1, 2])
                    center + normal * n.toDouble(),
                ];
                bool intact(Uint8List pixels) =>
                    samples.every((p) => _dryAt(pixels, capture.$2, p)) &&
                    samples.any((p) => _roadAt(pixels, capture.$2, p, theme));
                if (!intact(capture.$1)) {
                  for (final p in samples) {
                    final i = (p.dy.floor() * capture.$2 + p.dx.floor()) * 4;
                    debugPrint(
                      '$label gate $edge sample $p rgba=${capture.$1.sublist(i, i + 4)}',
                    );
                  }
                }
                expect(intact(capture.$1), isTrue, reason: '$label gate $edge');
                final cut = Uint8List.fromList(capture.$1);
                final i =
                    (center.dy.floor() * capture.$2 + center.dx.floor()) * 4;
                cut.setRange(i, i + 4, [39, 54, 110, 255]);
                expect(
                  intact(cut),
                  isFalse,
                  reason: '$label gate $edge: one-pixel water negative control',
                );
              }
              expect(tester.takeException(), isNull, reason: label);
            }
            await tester.pumpWidget(const SizedBox());
            controller.dispose();
          }
        }
      }
    },
  );
}
