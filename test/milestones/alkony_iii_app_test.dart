import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/presentation/board_frame.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/forest_picture_catalog.dart';
import 'package:hajnal/features/milestones/presentation/map_artwork_theme.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:vector_graphics/vector_graphics.dart' show vg;
import 'support/board_test_helpers.dart';
import 'support/osveny_fixture.dart';

void main() {
  testWidgets('Alkony III app matrix: shared async resource zone', (
    tester,
  ) async {
    final evidenceRoot =
        Platform.environment['OSVENY_EVIDENCE_ROOT'] ??
        'evidence/osveny-trace-v2';
    tester.view.physicalSize = const Size(1008, 1260);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(() async {
      await (FontLoader(
        'Roboto',
      )..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf'))).load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    });
    for (final basic in [false, true]) {
      for (final perspective in [false, true]) {
        for (final cinemaSize in [1, 2, 3]) {
          const cinema = Cell(7, 7);
          final far = cinemaSize;
          final southWest = cinemaSize == 1 ? 0 : cinemaSize - 1;
          final state = WaterState(
            {},
            [
              WaterTile(
                7,
                6,
                TileType.straight,
                1,
                variantId: 'straight_meadow',
              ),
              WaterTile(
                7 + far,
                7,
                TileType.straight,
                0,
                variantId: 'straight_meadow',
              ),
              WaterTile(
                7 + southWest,
                7 + far,
                TileType.straight,
                1,
                variantId: 'straight_meadow',
              ),
              WaterTile(
                6,
                7 + southWest,
                TileType.straight,
                0,
                variantId: 'straight_meadow',
              ),
              const WaterTile(
                2,
                8,
                TileType.straight,
                0,
                variantId: 'straight_gorge',
              ),
              const WaterTile(3, 8, TileType.tee, 2, variantId: 'tee_glade'),
              const WaterTile(
                4,
                8,
                TileType.curve,
                3,
                variantId: 'curve_meadow',
              ),
            ],
            stations: {
              'viharkertesz': const StationState(
                'viharkertesz',
                Cell(3, 4),
                1,
                true,
              ),
              'lookout': const StationState('lookout', Cell(4, 4), 1, true),
              'holdsteg': const StationState('holdsteg', Cell(10, 2), 3, true),
              'garden_cinema': StationState(
                'garden_cinema',
                cinema,
                cinemaSize,
                true,
              ),
            },
            perspective: perspective,
            extended: !basic,
            boardSeed: 466,
            showStationCards: false,
          );
          final controller = WaterController(OsvenyMemoryStore(state));
          await controller.refresh();
          final catalog = (await tester.runAsync(() => ForestCatalog.load()))!;
          final palette = ForestCatalog.fromJson(
            jsonDecode(
                  File(
                    'assets/artwork/milestones/dusk/catalog.json',
                  ).readAsStringSync(),
                )
                as Map<String, dynamic>,
          ).palette;
          final pictures = ForestPictureCatalog(maximumPictures: 128);

          await finishBoardWork(tester, () async {
            await pictures.prepareDuskMaterials();
            await pictures.prepare({
              for (final theme in MapArtworkTheme.values) ...{
                for (final tile in state.tiles)
                  theme.groundAsset(
                    basic
                        ? 'assets/artwork/milestones/sea/road_${tile.type.name}.svg'
                        : catalog.artworks[tile.variantId]!.ground,
                  ),
                for (final station in state.stations.values)
                  theme.groundAsset(
                    station.key == 'garden_cinema' && station.size <= 2
                        ? 'assets/artwork/milestones/sea/garden_cinema_${station.size}x${station.size}_ground.svg'
                        : catalog
                              .artworks['${station.key}_${station.size}x${station.size}']!
                              .ground,
                  ),
              },
            });
          }());
          final boundary = GlobalKey();
          final projection = perspective
              ? BoardProjection.perspective()
              : BoardProjection.flat();
          BoardCamera? activeCamera;
          final name =
              '${basic ? 'basic' : 'extended'}-${perspective ? '3d' : '2d'}-cinema$cinemaSize';
          BoardCamera camera(Offset focus, double zoom) => BoardCamera(
            viewport: const Rect.fromLTWH(0, 0, 1008, 1260),
            calibrationSide: 1008,
            worldFocus: focus,
            viewportFocus: const Offset(504, 630),
            projection: projection,
            zoom: zoom,
            constrainZoomOut: false,
          );
          Future<void> paint(MapArtworkTheme theme, BoardCamera camera) async {
            activeCamera = camera;

            await tester.pumpWidget(
              MaterialApp(
                home: RepaintBoundary(
                  key: boundary,
                  child: WaterBoardView(
                    controller: controller,
                    pictures: pictures,
                    onOpenCinema: () {},
                    fullscreen: true,
                    calibrationSide: 1008,
                    preparedCatalog: catalog,
                    frame: BoardFrame.capture(controller, 1008, camera: camera),
                    theme: theme,
                    requestedTheme: theme,
                    themePalette: theme == MapArtworkTheme.dusk
                        ? palette
                        : null,
                  ),
                ),
              ),
            );
            await waitForWaterBoard(tester);
            for (var i = 0; i < 1200; i++) {
              await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 25)),
              );
              await tester.pump();
              final ground = tester.widget<ForestGround>(
                find.byType(ForestGround),
              );
              final sources = <String>{
                for (final tile in state.tiles)
                  basic
                      ? 'assets/artwork/milestones/sea/road_${tile.type.name}.svg'
                      : catalog.artworks[tile.variantId]!.ground,
                for (final station in state.stations.values)
                  if (station.key == 'garden_cinema' && station.size <= 2)
                    'assets/artwork/milestones/sea/garden_cinema_${station.size}x${station.size}_ground.svg'
                  else
                    catalog
                        .artworks['${station.key}_${station.size}x${station.size}']!
                        .ground,
              };
              final ready = sources.every(
                (asset) =>
                    ground.svgPictures?.contains(theme.groundAsset(asset)) ==
                    true,
              );
              if (ready &&
                  (theme == MapArtworkTheme.classic ||
                      ground.svgPictures?.duskMaterials != null)) {
                break;
              }
              expect(
                i,
                lessThan(1199),
                reason:
                    'theme=$theme missing=${sources.where((asset) => ground.svgPictures?.contains(theme.groundAsset(asset)) != true).toList()} material=${ground.svgPictures?.duskMaterials != null}; errors=${tester.widgetList<Text>(find.byType(Text)).map((t) => t.data).toList()}',
              );
            }

            await tester.runAsync(vg.waitForPendingDecodes);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }

          Future<Uint8List> save(
            String suffix,
          ) async => (await tester.runAsync(() async {
            final render = tester.renderObject<RenderRepaintBoundary>(
              find.byKey(boundary),
            );
            final image = await render.toImage(pixelRatio: 1);
            final png = (await image.toByteData(
              format: ui.ImageByteFormat.png,
            ))!.buffer.asUint8List();
            final rgba = (await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            ))!.buffer.asUint8List();
            await Directory('$evidenceRoot/parity').create(recursive: true);
            await File(
              '$evidenceRoot/parity/$name-$suffix.png',
            ).writeAsBytes(png);
            if (suffix == 'alkony') {
              final material = tester
                  .widget<ForestGround>(find.byType(ForestGround))
                  .svgPictures!
                  .duskMaterials!;
              final recorder = ui.PictureRecorder();
              final expectedCanvas = Canvas(recorder)
                ..transform(
                  (activeCamera!.matrix..scaleByDouble(1 / 128, 1 / 128, 1, 1))
                      .storage,
                );
              expectedCanvas.drawRect(
                const Rect.fromLTWH(0, 0, 1792, 1792),
                material.meadow(),
              );
              final picture = recorder.endRecording();
              final expectedImage = await picture.toImage(
                image.width,
                image.height,
              );
              final expected = (await expectedImage.toByteData(
                format: ui.ImageByteFormat.rawRgba,
              ))!.buffer.asUint8List();
              final samples = <Map<String, Object?>>[];
              final regions = <String, Rect>{
                'station': const Rect.fromLTRB(3.1, 4.1, 3.5, 4.4),
                'bridge': const Rect.fromLTRB(3.9, 4.18, 4.1, 4.38),
                'road-shoulder': const Rect.fromLTRB(3.1, 8.08, 3.4, 8.3),
              };
              for (final entry in regions.entries) {
                var matched = 0;
                for (
                  var y = entry.value.top;
                  y < entry.value.bottom && matched < 5;
                  y += .025
                ) {
                  for (
                    var x = entry.value.left;
                    x < entry.value.right && matched < 5;
                    x += .025
                  ) {
                    final point = activeCamera!.project(Offset(x, y));
                    if (!(Offset.zero &
                            Size(
                              image.width.toDouble(),
                              image.height.toDouble(),
                            ))
                        .contains(point)) {
                      continue;
                    }
                    final index =
                        (point.dy.floor() * image.width + point.dx.floor()) * 4;
                    if ([0, 1, 2, 3].every(
                      (c) => (rgba[index + c] - expected[index + c]).abs() <= 2,
                    )) {
                      samples.add({
                        'region': entry.key,
                        'world': [x, y],
                        'screen': [point.dx, point.dy],
                        'actual': rgba.sublist(index, index + 4),
                        'material': expected.sublist(index, index + 4),
                      });
                      matched++;
                    }
                  }
                }
                expect(
                  matched,
                  5,
                  reason:
                      'undecorated app ${entry.key} must use the exact world material',
                );
              }
              await File(
                '$evidenceRoot/parity/$name-world-samples.json',
              ).writeAsString(jsonEncode(samples));
              expectedImage.dispose();
              picture.dispose();
            }
            image.dispose();
            return rgba;
          }))!;
          final broad = camera(const Offset(7, 7), .5);
          await paint(MapArtworkTheme.classic, broad);
          final classic = await save('regi');
          await paint(MapArtworkTheme.dusk, broad);
          await save('alkony');
          await paint(
            MapArtworkTheme.dusk,
            camera(Offset(7 + cinemaSize / 2, 7 + cinemaSize / 2), 1.5),
          );
          await save('cinema-close');
          await paint(MapArtworkTheme.dusk, camera(const Offset(4, 4.5), 2));
          await save('bridge-close');
          await paint(MapArtworkTheme.dusk, camera(const Offset(3.5, 8.5), 2));
          await save('roads-close');
          await paint(MapArtworkTheme.classic, broad);
          final restored = await save('regi-restored');
          expect(
            listEquals(restored, classic),
            isTrue,
            reason: 'Classic pixels must survive the round trip unchanged',
          );
          expect(controller.state, same(state));
          await tester.pumpWidget(const SizedBox());
          await controller.close();
          controller.dispose();
          pictures.dispose();
        }
      }
    }
  });
}
