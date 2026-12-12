import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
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

// The same scene and camera are used in both checkouts. Evidence is opt-in to
// keep the ordinary test suite independent of filesystem output.
final _phase = Platform.environment['ALKONY_V4_VISUAL_PHASE'] ?? '';
const _roads = <WaterTile>[
  WaterTile(4, 4, TileType.straight, 0, variantId: 'straight_meadow'),
  WaterTile(5, 4, TileType.straight, 0, variantId: 'straight_pines'),
  WaterTile(6, 4, TileType.straight, 0, variantId: 'straight_gorge'),
  WaterTile(4, 5, TileType.curve, 0, variantId: 'curve_meadow'),
  WaterTile(5, 5, TileType.curve, 0, variantId: 'curve_fern'),
  WaterTile(6, 5, TileType.curve, 0, variantId: 'curve_reeds'),
  WaterTile(4, 6, TileType.tee, 0, variantId: 'tee_glade'),
  WaterTile(5, 6, TileType.tee, 0, variantId: 'tee_spring'),
  WaterTile(6, 6, TileType.tee, 0, variantId: 'tee_waypost'),
];

bool _isWater(Uint8List bytes, int width, Offset p) {
  final x = p.dx.floor(), y = p.dy.floor();
  final i = (y * width + x) * 4;
  if (x < 0 || x >= width || y < 0 || i + 3 >= bytes.length) return false;
  return bytes[i + 2] > bytes[i] + 12 && bytes[i + 2] > bytes[i + 1] + 7;
}

bool _isRoad(Uint8List bytes, int width, Offset p) {
  final x = p.dx.floor(), y = p.dy.floor();
  final i = (y * width + x) * 4;
  if (x < 0 || x >= width || y < 0 || i + 3 >= bytes.length) return false;
  final r = bytes[i], g = bytes[i + 1], b = bytes[i + 2];
  return r > 150 && g > 110 && r > b + 15 && g > b + 3;
}

bool _isThemeWater(
  Uint8List bytes,
  int width,
  Offset p,
  MapArtworkTheme theme,
) {
  final x = p.dx.floor(), y = p.dy.floor();
  final i = (y * width + x) * 4;
  if (x < 0 || x >= width || y < 0 || i + 3 >= bytes.length) return false;
  final r = bytes[i], g = bytes[i + 1], b = bytes[i + 2];
  return theme == MapArtworkTheme.dusk
      ? b > r + 12 && b > g + 7
      : b > r + 10 && b > g - 5;
}

Future<void> _save(ui.Image image, String name, {Rect? crop}) async {
  if (_phase.isEmpty) return;
  ui.Image result = image;
  if (crop != null) {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawImageRect(
      image,
      crop,
      Rect.fromLTWH(0, 0, crop.width, crop.height),
      Paint(),
    );
    final picture = recorder.endRecording();
    result = await picture.toImage(crop.width.toInt(), crop.height.toInt());
    picture.dispose();
  }
  final data = (await result.toByteData(format: ui.ImageByteFormat.png))!;
  final file = File('evidence/alkony-v4/$_phase/$name.png');
  await file.parent.create(recursive: true);
  await file.writeAsBytes(data.buffer.asUint8List());
  if (crop != null) result.dispose();
}

void main() {
  testWidgets('placed V4 roads and stations: fixed camera, projections and themes', (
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
    final stationIds = [
      for (final key in ['forditott_obszervatorium', 'csillagvonat'])
        for (final n in [1, 2, 3]) '${key}_${n}x$n',
    ];
    final ids = [
      ..._roads.map((r) => r.variantId),
      ...stationIds,
      'holdsteg_3x3',
      'leghajokikoto_3x3',
      'vampirkastely_3x3',
    ];
    final ready = await finishBoardWork(tester, () async {
      await pictures.prepareDuskMaterials();
      return pictures.prepare({
        for (final theme in MapArtworkTheme.values)
          for (final id in ids) theme.groundAsset(catalog.artworks[id]!.ground),
      });
    }());
    expect(ready, isTrue);
    final boundary = GlobalKey();

    Future<(Uint8List, int)> capture({
      required WaterState state,
      required MapArtworkTheme theme,
      required bool perspective,
      required double zoom,
      required Offset focus,
      required String name,
      Set<Cell> expectedRoads = const {},
      Cell? expectedStation,
      bool northCrop = false,
      Map<String, Offset> cropPoints = const {},
    }) async {
      final controller = WaterController(OsvenyMemoryStore(state));
      await controller.refresh();
      final camera = BoardCamera(
        viewport: const Rect.fromLTWH(0, 0, 700, 700),
        calibrationSide: 700,
        worldFocus: focus,
        viewportFocus: const Offset(350, 350),
        projection: perspective
            ? BoardProjection.perspective()
            : BoardProjection.flat(),
        zoom: zoom,
        constrainZoomOut: false,
      );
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
              frame: BoardFrame.capture(controller, 700, camera: camera),
              theme: theme,
              requestedTheme: theme,
              themePalette: theme == MapArtworkTheme.dusk ? palette : null,
              onDrawn: (_, items) => draws.addAll(items),
            ),
          ),
        ),
      );
      await waitForWaterBoard(tester, complete: true);
      await tester.runAsync(vg.waitForPendingDecodes);
      await tester.pumpAndSettle();
      expect(
        draws
            .where((d) => d.kind == 'road' && !d.preview)
            .map((d) => d.cell)
            .toSet(),
        containsAll(expectedRoads),
        reason: name,
      );
      if (expectedStation != null) {
        expect(
          draws.any(
            (d) =>
                d.kind == 'station' && d.cell == expectedStation && !d.preview,
          ),
          isTrue,
          reason: name,
        );
      }
      final capture = (await tester.runAsync(() async {
        final image =
            await (boundary.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage();
        final raw = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        await _save(image, name);
        if (northCrop) {
          final p = camera.project(const Offset(6.5, 6));
          await _save(
            image,
            '$name-north-port',
            crop: Rect.fromLTWH(p.dx - 45, p.dy - 45, 90, 90),
          );
        }
        for (final crop in cropPoints.entries) {
          final p = camera.project(crop.value);
          await _save(
            image,
            '$name-${crop.key}',
            crop: Rect.fromLTWH(p.dx - 45, p.dy - 45, 90, 90),
          );
        }
        final result = (
          Uint8List.fromList(raw.buffer.asUint8List()),
          image.width,
        );
        image.dispose();
        return result;
      }))!;
      expect(tester.takeException(), isNull, reason: name);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      return capture;
    }

    for (final perspective in [false, true]) {
      for (final extended in [false, true]) {
        for (final theme in MapArtworkTheme.values) {
          for (final zoom in [0.85, 1.4]) {
            final camera = BoardCamera(
              viewport: const Rect.fromLTWH(0, 0, 700, 700),
              calibrationSide: 700,
              worldFocus: const Offset(5.43, 5.37),
              viewportFocus: const Offset(350, 350),
              projection: perspective
                  ? BoardProjection.perspective()
                  : BoardProjection.flat(),
              zoom: zoom,
              constrainZoomOut: false,
            );
            final name =
                'roads-${theme.name}-${perspective ? '3d' : '2d'}-${extended ? 'extended' : 'basic'}-z$zoom';
            final pixels = await capture(
              state: WaterState(
                {},
                _roads,
                perspective: perspective,
                extended: extended,
                showStationCards: false,
              ),
              theme: theme,
              perspective: perspective,
              zoom: zoom,
              focus: const Offset(5.43, 5.37),
              name: name,
              expectedRoads: _roads.map((r) => Cell(r.column, r.row)).toSet(),
            );
            // Straight variants cross both boundaries, in the real retained renderer.
            for (final edge in [const Offset(5, 4.5), const Offset(6, 4.5)]) {
              for (final step in [-2, -1, 0, 1, 2]) {
                final p = camera.project(edge + Offset(step * .01, 0));
                expect(
                  _isWater(pixels.$1, pixels.$2, p),
                  isFalse,
                  reason: '$name road seam $edge',
                );
                expect(
                  _isRoad(pixels.$1, pixels.$2, p),
                  isTrue,
                  reason:
                      '$name must not have a dark or cut road seam at $edge',
                );
              }
            }
          }
        }
      }
    }
    // One connected road network: straight -> curve -> rotated straight ->
    // rotated T -> straight. Rotate the entire network once more to exercise
    // both sides of each connection in both axis directions.
    const mixed = <WaterTile>[
      WaterTile(4, 4, TileType.straight, 0, variantId: 'straight_pines'),
      WaterTile(5, 4, TileType.curve, 0, variantId: 'curve_reeds'),
      WaterTile(5, 3, TileType.straight, 1, variantId: 'straight_meadow'),
      WaterTile(5, 2, TileType.tee, 1, variantId: 'tee_spring'),
      WaterTile(4, 2, TileType.straight, 0, variantId: 'straight_gorge'),
    ];
    const links = <(int, int, int)>[(0, 1, 1), (1, 2, 0), (2, 3, 0), (3, 4, 3)];
    const directions = <Offset>[
      Offset(0, -1),
      Offset(1, 0),
      Offset(0, 1),
      Offset(-1, 0),
    ];
    for (final rotation in [0, 1]) {
      Offset rotate(Offset p) =>
          rotation == 0 ? p : Offset(5.5 - (p.dy - 3.5), 3.5 + (p.dx - 5.5));
      final placed = [
        for (final tile in mixed)
          () {
            final p = rotate(Offset(tile.column + .5, tile.row + .5));
            return WaterTile(
              p.dx.floor(),
              p.dy.floor(),
              tile.type,
              (tile.turns + rotation) % 4,
              variantId: tile.variantId,
            );
          }(),
      ];
      for (final (a, b, side) in links) {
        final direction = (side + rotation) % 4;
        expect(
          PathRules.mask(placed[a].type, placed[a].turns) & (1 << direction),
          isNot(0),
        );
        expect(
          PathRules.mask(placed[b].type, placed[b].turns) &
              (1 << ((direction + 2) % 4)),
          isNot(0),
        );
        expect(
          Cell(
            placed[a].column + directions[direction].dx.toInt(),
            placed[a].row + directions[direction].dy.toInt(),
          ),
          Cell(placed[b].column, placed[b].row),
          reason: 'fixture tiles must share the measured edge',
        );
      }
      for (final perspective in [false, true]) {
        for (final extended in [false, true]) {
          for (final theme in MapArtworkTheme.values) {
            for (final zoom in [0.85, 1.4]) {
              const focus = Offset(5.13, 3.37);
              final camera = BoardCamera(
                viewport: const Rect.fromLTWH(0, 0, 700, 700),
                calibrationSide: 700,
                worldFocus: focus,
                viewportFocus: const Offset(350, 350),
                projection: perspective
                    ? BoardProjection.perspective()
                    : BoardProjection.flat(),
                zoom: zoom,
                constrainZoomOut: false,
              );
              final name =
                  'mixed-r$rotation-${theme.name}-${perspective ? '3d' : '2d'}-${extended ? 'extended' : 'basic'}-z$zoom';
              final edges = <Offset>[
                for (final (a, _, side) in links)
                  Offset(placed[a].column + .5, placed[a].row + .5) +
                      directions[(side + rotation) % 4] * .5,
              ];
              final pixels = await capture(
                state: WaterState(
                  {},
                  placed,
                  perspective: perspective,
                  extended: extended,
                  showStationCards: false,
                ),
                theme: theme,
                perspective: perspective,
                zoom: zoom,
                focus: focus,
                name: name,
                expectedRoads: placed.map((r) => Cell(r.column, r.row)).toSet(),
                cropPoints:
                    theme == MapArtworkTheme.dusk &&
                        extended &&
                        !perspective &&
                        zoom == 1.4
                    ? {
                        for (var i = 0; i < edges.length; i++)
                          'seam-$i': edges[i],
                      }
                    : const {},
              );
              for (var i = 0; i < links.length; i++) {
                final edge = edges[i];
                final direction = directions[(links[i].$3 + rotation) % 4];
                bool intact(Uint8List bytes) => [-2, -1, 0, 1, 2].every(
                  (step) => _isRoad(
                    bytes,
                    pixels.$2,
                    camera.project(edge + direction * (step * .01)),
                  ),
                );
                expect(
                  intact(pixels.$1),
                  isTrue,
                  reason: '$name connected mixed seam $i at $edge',
                );
                final broken = Uint8List.fromList(pixels.$1);
                final center = camera.project(edge);
                final projected =
                    camera.project(edge + direction * .1) - center;
                final normal = projected / projected.distance;
                final across = Offset(-direction.dy, direction.dx);
                final lateralProjection =
                    camera.project(edge + across * .1) - center;
                final lateral = lateralProjection / lateralProjection.distance;
                for (var n = -3; n <= 3; n++) {
                  for (var t = -24; t <= 24; t++) {
                    final p =
                        center + normal * n.toDouble() + lateral * t.toDouble();
                    final x = p.dx.floor(), y = p.dy.floor();
                    final index = (y * pixels.$2 + x) * 4;
                    if (x >= 0 &&
                        x < pixels.$2 &&
                        y >= 0 &&
                        index + 3 < broken.length) {
                      broken.setRange(index, index + 4, [0, 0, 0, 255]);
                    }
                  }
                }
                expect(
                  intact(broken),
                  isFalse,
                  reason:
                      '$name must reject an artificial black seam across the road',
                );
              }
            }
          }
        }
      }
    }
    for (final station in ['forditott_obszervatorium', 'csillagvonat']) {
      for (final extent in [1, 2, 3]) {
        for (final perspective in [false, true]) {
          for (final theme in MapArtworkTheme.values) {
            final tiles = <WaterTile>[
              const WaterTile(
                6,
                5,
                TileType.straight,
                1,
                variantId: 'straight_pines',
              ),
              WaterTile(
                6 + extent,
                6,
                TileType.straight,
                0,
                variantId: 'straight_gorge',
              ),
            ];
            final name =
                '$station-${extent}x$extent-${theme.name}-${perspective ? '3d' : '2d'}';
            final pixels = await capture(
              state: WaterState(
                {},
                tiles,
                stations: {
                  station: StationState(
                    station,
                    const Cell(6, 6),
                    extent,
                    true,
                  ),
                },
                perspective: perspective,
                extended: true,
                showStationCards: false,
              ),
              theme: theme,
              perspective: perspective,
              zoom: 1.4,
              focus: Offset(6.13 + extent / 2, 6.17 + extent / 2),
              name: name,
              expectedRoads: tiles.map((r) => Cell(r.column, r.row)).toSet(),
              expectedStation: const Cell(6, 6),
              northCrop:
                  station == 'csillagvonat' &&
                  extent == 1 &&
                  theme == MapArtworkTheme.dusk &&
                  !perspective,
            );
            final camera = BoardCamera(
              viewport: const Rect.fromLTWH(0, 0, 700, 700),
              calibrationSide: 700,
              worldFocus: Offset(6.13 + extent / 2, 6.17 + extent / 2),
              viewportFocus: const Offset(350, 350),
              projection: perspective
                  ? BoardProjection.perspective()
                  : BoardProjection.flat(),
              zoom: 1.4,
              constrainZoomOut: false,
            );
            for (final (edge, along) in [
              (const Offset(6.5, 6), const Offset(0, 1)),
              (Offset(6.0 + extent, 6.5), const Offset(1, 0)),
            ]) {
              for (final step in [-2, -1, 0, 1, 2]) {
                final p = camera.project(edge + along * (step * .01));
                expect(
                  _isRoad(pixels.$1, pixels.$2, p),
                  isTrue,
                  reason:
                      '$name road-station gate $edge must remain visibly continuous',
                );
              }
              final screen = camera.project(edge);
              final cut = Uint8List.fromList(pixels.$1);
              final index =
                  (screen.dy.floor() * pixels.$2 + screen.dx.floor()) * 4;
              cut.setRange(index, index + 4, [0, 0, 0, 255]);
              expect(
                _isRoad(cut, pixels.$2, screen),
                isFalse,
                reason: '$name road-station gate must reject a black cut',
              );
            }
          }
        }
      }
    }
    // Adjacent station grounds, Holdsteg and a genuine bridge water cut in the
    // same placed board. This uses the same fixed scene in the old checkout.
    for (final perspective in [false, true]) {
      for (final theme in MapArtworkTheme.values) {
        final bridge = const WaterTile(
          9,
          7,
          TileType.straight,
          0,
          variantId: 'straight_gorge',
        );
        final name =
            'neighbours-water-${theme.name}-${perspective ? '3d' : '2d'}';
        final pixels = await capture(
          state: WaterState(
            {},
            [bridge],
            stations: const {
              'leghajokikoto': StationState(
                'leghajokikoto',
                Cell(4, 4),
                3,
                true,
              ),
              'vampirkastely': StationState(
                'vampirkastely',
                Cell(7, 4),
                3,
                true,
              ),
              'holdsteg': StationState('holdsteg', Cell(10, 4), 3, true),
            },
            perspective: perspective,
            extended: true,
            showStationCards: false,
          ),
          theme: theme,
          perspective: perspective,
          zoom: .75,
          focus: const Offset(8.43, 5.37),
          name: name,
          expectedRoads: {const Cell(9, 7)},
          expectedStation: const Cell(4, 4),
          cropPoints: const {
            'station-grass': Offset(7, 5.5),
            'bridge-water': Offset(9.5, 7.8),
            'holdsteg': Offset(12.35, 5.5),
          },
        );
        // These are independently classified in alkony_v4_visual_geometry_test:
        // both bridge samples and the dock sample are real open water, whereas
        // the adjacent-station sample is inside the shared dry-land mask.
        if (!perspective) {
          final camera = BoardCamera(
            viewport: const Rect.fromLTWH(0, 0, 700, 700),
            calibrationSide: 700,
            worldFocus: const Offset(8.43, 5.37),
            viewportFocus: const Offset(350, 350),
            projection: BoardProjection.flat(),
            zoom: .75,
            constrainZoomOut: false,
          );
          for (final world in [
            const Offset(9.5, 7.2),
            const Offset(9.5, 7.8),
            const Offset(12.8, 5.3),
          ]) {
            final screen = camera.project(world);
            expect(
              _isThemeWater(pixels.$1, pixels.$2, screen, theme),
              isTrue,
              reason: '$name open water $world must remain visible',
            );
            final painted = Uint8List.fromList(pixels.$1);
            final i = (screen.dy.floor() * pixels.$2 + screen.dx.floor()) * 4;
            painted.setRange(i, i + 4, [108, 117, 75, 255]);
            expect(
              _isThemeWater(painted, pixels.$2, screen, theme),
              isFalse,
              reason: '$name must reject painting the water sample green',
            );
          }
          expect(
            _isThemeWater(
              pixels.$1,
              pixels.$2,
              camera.project(const Offset(7, 5.5)),
              theme,
            ),
            isFalse,
            reason: '$name adjacent station connector must remain dry',
          );
        }
      }
    }
  });
}
