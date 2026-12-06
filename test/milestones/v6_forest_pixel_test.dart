import 'support/board_test_helpers.dart';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/presentation/board_frame.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';

class _Store implements WaterBoardStore {
  _Store(this.state);
  final WaterState state;
  @override
  Future<WaterState> load() async => state;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  for (final perspective in [false, true]) {
    for (final zoom in [1.0, 1.5, 2.0]) {
      testWidgets(
        '3×3 cinema photo is gray then colored in ${perspective ? '3D' : '2D'} at $zoom×',
        (tester) async {
          tester.view.physicalSize = const Size(412, 892);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.pumpWidget(const MaterialApp(home: SizedBox()));
          final catalog = await tester.runAsync(() async {
            final loaded = await ForestCatalog.load();
            final context = tester.element(find.byType(SizedBox).first);
            await prepareForestAssets(context, loaded);
            await precacheImage(
              const AssetImage(
                'assets/artwork/milestones/rewards/rambo_panda_preview.webp',
              ),
              context,
            );
            return loaded;
          });
          expect(catalog, isNotNull);
          final projection = perspective
              ? BoardProjection.perspective()
              : BoardProjection.flat();
          final camera = BoardCamera(
            viewport: const Rect.fromLTWH(0, 0, 350, 350),
            calibrationSide: 350,
            zoom: zoom,
            worldFocus: const Offset(7.5, 7.5),
            viewportFocus: projection.project(const Offset(.5, .5)) * 350,
            projection: projection,
          );
          final boundary = GlobalKey();
          var opened = 0;
          Future<(WaterController, Uint8List)> show(bool reached) async {
            final controller = WaterController(
              _Store(
                WaterState(
                  {},
                  const [
                    WaterTile(3, 8, TileType.straight, 0),
                    WaterTile(4, 8, TileType.straight, 0),
                    WaterTile(5, 8, TileType.straight, 0),
                  ],
                  stations: {
                    'lookout': const StationState(
                      'lookout',
                      Cell(2, 8),
                      1,
                      true,
                    ),
                    'garden_cinema': StationState(
                      'garden_cinema',
                      const Cell(6, 6),
                      3,
                      reached,
                    ),
                  },
                  earnedRewards: reached ? {'rambo_panda'} : {},
                  perspective: perspective,
                  extended: true,
                  showStationCards: false,
                ),
              ),
            );
            await controller.refresh();
            await tester.pumpWidget(
              MaterialApp(
                home: Center(
                  child: RepaintBoundary(
                    key: boundary,
                    child: SizedBox.square(
                      dimension: 350,
                      child: WaterBoardView(
                        controller: controller,
                        onOpenCinema: () => opened++,
                        preparedCatalog: catalog,
                        frame: BoardFrame.capture(
                          controller,
                          350,
                          camera: camera,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
            await waitForWaterBoard(tester);
            final pixels = (await tester.runAsync(() async {
              final render =
                  boundary.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary;
              final image = await render.toImage();
              final raw = (await image.toByteData(
                format: ui.ImageByteFormat.rawRgba,
              ))!.buffer.asUint8List();
              if (Platform.environment.containsKey('V6_ART_CAPTURE')) {
                final png = (await image.toByteData(
                  format: ui.ImageByteFormat.png,
                ))!.buffer.asUint8List();
                await Directory('evidence/v6-art').create(recursive: true);
                await File(
                  'evidence/v6-art/cinema-${perspective ? '3d' : '2d'}-$zoom-${reached ? 'color' : 'gray'}.png',
                ).writeAsBytes(png);
              }
              image.dispose();
              return raw;
            }))!;
            return (controller, pixels);
          }

          final (lockedController, locked) = await show(false);
          final (activeController, active) = await show(true);
          final surface =
              catalog!.artworks['garden_cinema_3x3']!.screenSurface!;
          final sprite = catalog.sprites[surface.sprite]!;
          final worldPin = const Offset(6, 6) + surface.worldPin / 128;
          var gray = 0;
          var colorful = 0;
          for (var y = 0; y < 5; y++) {
            for (var x = 0; x < 8; x++) {
              final delta =
                  (Offset(37 + x * 14.0, 38 + y * 8.0) - sprite.pin) *
                  surface.scale;
              final p = perspective
                  ? camera.project(worldPin) +
                        delta * camera.uprightScale(worldPin)
                  : camera.project(worldPin + delta / 128);
              final index = (p.dy.floor() * 350 + p.dx.floor()) * 4;
              int spread(Uint8List bytes) =>
                  math.max(
                    bytes[index],
                    math.max(bytes[index + 1], bytes[index + 2]),
                  ) -
                  math.min(
                    bytes[index],
                    math.min(bytes[index + 1], bytes[index + 2]),
                  );
              if (spread(locked) <= 3) gray++;
              if (spread(active) >= 20) colorful++;
            }
          }
          expect(
            gray,
            greaterThan(30),
            reason: 'locked pixels are desaturated',
          );
          expect(
            colorful,
            greaterThan(12),
            reason: 'the same pixels reveal the color photo on arrival',
          );
          final point =
              camera.project(worldPin) +
              (const Offset(90, 56) - sprite.pin) *
                  surface.scale *
                  camera.uprightScale(worldPin);
          await tester.tapAt(
            tester.getRect(find.byKey(const Key('water-board'))).topLeft +
                point,
          );
          await tester.pump();
          expect(opened, 1);
          await tester.pumpWidget(const SizedBox());
          lockedController.dispose();
          activeController.dispose();
        },
      );
    }
  }
}
