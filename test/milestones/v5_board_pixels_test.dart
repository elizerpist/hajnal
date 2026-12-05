import 'dart:ui' as ui;
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/presentation/board_frame.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';

class _Store implements WaterBoardStore {
  _Store(this.perspective, this.extended);
  final bool perspective, extended;
  @override
  Future<WaterState> load() async => WaterState(
    {for (final type in TileType.values) type: 4},
    const [
      WaterTile(5, 6, TileType.straight, 0, variantId: 'straight_pines'),
      WaterTile(6, 6, TileType.tee, 0, variantId: 'tee_waypost'),
      WaterTile(6, 7, TileType.curve, 1, variantId: 'curve_reeds'),
      WaterTile(7, 7, TileType.curve, 3, variantId: 'curve_reeds'),
      WaterTile(7, 8, TileType.straight, 1, variantId: 'straight_pines'),
    ],
    stations: {'lookout': const StationState('lookout', Cell(4, 6), 1, true)},
    perspective: perspective,
    extended: extended,
    showStationCards: false,
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _LookoutStore implements WaterBoardStore {
  _LookoutStore(this.size, this.perspective);
  final int size;
  final bool perspective;
  @override
  Future<WaterState> load() async => WaterState(
    {},
    [],
    stations: {
      'lookout': StationState('lookout', const Cell(6, 6), size, true),
    },
    perspective: perspective,
    showStationCards: false,
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  for (final size in [1, 2]) {
    for (final perspective in [false, true]) {
      for (final fullscreen in [false, true]) {
        testWidgets(
          'Basic cold first ready frame has ${size}x$size station and panda $perspective/$fullscreen',
          (tester) async {
            tester.view.physicalSize = const Size(412, 892);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            svg.cache.clear();
            rootBundle.evict(forestCatalogAsset);
            await tester.runAsync(() async {
              await (FontLoader(
                    'Roboto',
                  )..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf')))
                  .load();
              await (FontLoader('MaterialIcons')..addFont(
                    rootBundle.load('fonts/MaterialIcons-Regular.otf'),
                  ))
                  .load();
            });
            final controller = WaterController(
              _LookoutStore(size, perspective),
            );
            await controller.refresh();
            final key = GlobalKey();
            await tester.pumpWidget(
              MaterialApp(
                theme: hajnalTheme(),
                home: Center(
                  child: RepaintBoundary(
                    key: key,
                    child: SizedBox(
                      width: fullscreen ? 412 : 380,
                      height: fullscreen ? 892 : 380,
                      child: WaterBoardView(
                        controller: controller,
                        onOpenCinema: () {},
                        fullscreen: fullscreen,
                        calibrationSide: 380,
                      ),
                    ),
                  ),
                ),
              ),
            );
            expect(
              find.byKey(const Key('water-board-loading')),
              findsOneWidget,
            );
            // Observe the first ready frame; do not settle an incomplete scene.
            for (
              var i = 0;
              i < 400 &&
                  find.byKey(const Key('water-board')).evaluate().isEmpty;
              i++
            ) {
              await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 25)),
              );
              await tester.pump();
            }
            expect(find.byKey(const Key('water-board')), findsOneWidget);
            final catalog = (await tester.runAsync(ForestCatalog.load))!;
            final actor = catalog.artworks['lookout_${size}x$size']!.actor!;
            final projection = perspective
                ? BoardProjection.perspective()
                : BoardProjection.flat();
            final camera = BoardCamera(
              viewport:
                  Offset.zero &
                  (fullscreen ? const Size(412, 892) : const Size(380, 380)),
              calibrationSide: 380,
              worldFocus: const Offset(6.5, 6.5),
              viewportFocus: fullscreen
                  ? const Offset(206, 379.1)
                  : projection.project(const Offset(.5, .5)) * 380,
              projection: projection,
            );
            final worldPin = const Offset(6, 6) + actor.worldPin / 128;
            final scale = camera.uprightScale(worldPin) * actor.scale;
            final actorBounds =
                (camera.project(worldPin) - actor.sprite.pin * scale) &
                Size(
                  actor.sprite.size.width * scale,
                  actor.sprite.size.height * scale,
                );
            final groundPath = Path()
              ..addPolygon([
                camera.project(const Offset(6, 6)),
                camera.project(Offset(6 + size.toDouble(), 6)),
                camera.project(
                  Offset(6 + size.toDouble(), 6 + size.toDouble()),
                ),
                camera.project(Offset(6, 6 + size.toDouble())),
              ], true);
            final counts = (await tester.runAsync(() async {
              final image =
                  await (key.currentContext!.findRenderObject()!
                          as RenderRepaintBoundary)
                      .toImage();
              final rgba = (await image.toByteData(
                format: ui.ImageByteFormat.rawRgba,
              ))!.buffer.asUint8List();
              var ground = 0, darkPanda = 0, creamPanda = 0;
              final scan = groundPath
                  .getBounds()
                  .expandToInclude(actorBounds)
                  .intersect(camera.viewport);
              for (var y = scan.top.floor(); y < scan.bottom.ceil(); y++) {
                for (var x = scan.left.floor(); x < scan.right.ceil(); x++) {
                  final p = Offset(x + .5, y + .5),
                      i = (y * image.width + x) * 4;
                  final r = rgba[i], g = rgba[i + 1], b = rgba[i + 2];
                  if (groundPath.contains(p) &&
                      !actorBounds.contains(p) &&
                      g > r + 5 &&
                      g > b + 20) {
                    ground++;
                  }
                  if (actorBounds.contains(p)) {
                    if (r < 80 && g < 80 && b < 80) darkPanda++;
                    if (r > 220 && g > 200 && b > 185) creamPanda++;
                  }
                }
              }
              if (Platform.environment.containsKey('V5_BOARD_CAPTURE')) {
                final png = (await image.toByteData(
                  format: ui.ImageByteFormat.png,
                ))!.buffer.asUint8List();
                await Directory('evidence/v5-board').create(recursive: true);
                await File(
                  'evidence/v5-board/basic-cold-${size}x$size-${perspective ? '3d' : '2d'}-${fullscreen ? 'fullscreen' : 'compact'}.png',
                ).writeAsBytes(png);
              }
              image.dispose();
              return (ground, darkPanda, creamPanda);
            }))!;
            expect(
              counts.$1,
              greaterThan(100),
              reason: 'station ground must be painted on the first ready frame',
            );
            expect(
              counts.$2,
              greaterThan(8),
              reason: 'separate panda dark body must be painted',
            );
            expect(
              counts.$3,
              greaterThan(8),
              reason: 'separate panda cream head must be painted',
            );
            await tester.pumpWidget(const SizedBox());
            controller.dispose();
          },
        );
      }
    }
  }
  for (final perspective in [false, true]) {
    for (final extended in [false, true]) {
      testWidgets(
        'same target pixels after mode/pan first frame $perspective/$extended',
        (tester) async {
          tester.view.physicalSize = const Size(412, 892);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.runAsync(() async {
            await (FontLoader('Roboto')
                  ..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf')))
                .load();
            await (FontLoader('MaterialIcons')
                  ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
                .load();
          });
          svg.cache.clear();
          rootBundle.evict(forestCatalogAsset);
          final controller = WaterController(_Store(perspective, extended));
          await controller.refresh();
          final boundary = GlobalKey();
          var fullscreen = false;
          late StateSetter update;
          await tester.pumpWidget(
            MaterialApp(
              theme: hajnalTheme(),
              home: StatefulBuilder(
                builder: (context, setState) {
                  update = setState;
                  return Center(
                    child: RepaintBoundary(
                      key: boundary,
                      child: SizedBox(
                        width: fullscreen ? 412 : 380,
                        height: fullscreen ? 892 : 380,
                        child: AnimatedBuilder(
                          animation: controller,
                          builder: (context, _) => WaterBoardView(
                            controller: controller,
                            onOpenCinema: () {},
                            fullscreen: fullscreen,
                            calibrationSide: 380,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          );
          for (
            var i = 0;
            i < 200 && find.byKey(const Key('water-board')).evaluate().isEmpty;
            i++
          ) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 25)),
            );
            await tester.pump();
          }
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('water-board')), findsOneWidget);
          const target = Cell(7, 9);
          Future<List<int>> check() async {
            final projection = perspective
                ? BoardProjection.perspective()
                : BoardProjection.flat();
            final camera = BoardCamera(
              viewport:
                  Offset.zero &
                  (fullscreen ? const Size(412, 892) : const Size(380, 380)),
              calibrationSide: 380,
              worldFocus: Offset(
                controller.origin.column + 3.5,
                controller.origin.row + 3.5,
              ),
              viewportFocus: fullscreen
                  ? const Offset(206, 379.1)
                  : projection.project(const Offset(.5, .5)) * 380,
              projection: projection,
            );
            final frame = BoardFrame.capture(controller, 380, camera: camera);
            final geometry = frame.visibleTargets.singleWhere(
              (t) => t.cell == target,
            );
            return (await tester.runAsync(() async {
              final image =
                  await (boundary.currentContext!.findRenderObject()!
                          as RenderRepaintBoundary)
                      .toImage();
              final bytes = (await image.toByteData(
                format: ui.ImageByteFormat.rawRgba,
              ))!.buffer.asUint8List();
              List<int> pixel(Offset p) {
                final x = p.dx.floor(), y = p.dy.floor();
                final i = (y * image.width + x) * 4;
                return bytes.sublist(i, i + 4);
              }

              var hits = 0;
              for (final metric in geometry.outline.computeMetrics()) {
                for (double d = 2; d < metric.length; d += 8) {
                  final p = metric.getTangentForOffset(d)!.position;
                  if (!camera.viewport.deflate(2).contains(p)) continue;
                  for (var dy = -1; dy <= 1; dy++) {
                    for (var dx = -1; dx <= 1; dx++) {
                      final c = pixel(p + Offset(dx.toDouble(), dy.toDouble()));
                      if (c[0] > c[1] + 15 && c[2] > c[1] + 15) hits++;
                    }
                  }
                }
              }
              var plusHits = 0;
              for (var dy = -5; dy <= 5; dy++) {
                for (var dx = -5; dx <= 5; dx++) {
                  final c = pixel(
                    geometry.center + Offset(dx.toDouble(), dy.toDouble()),
                  );
                  if (c[0] > c[1] + 15 && c[2] > c[1] + 15) plusHits++;
                }
              }
              final center = pixel(geometry.center);
              expect(
                hits,
                greaterThan(6),
                reason: 'purple outline must exist on this frame',
              );
              expect(
                plusHits,
                greaterThan(3),
                reason: 'plus must exist on this frame',
              );
              if (Platform.environment.containsKey('V5_BOARD_CAPTURE')) {
                final png = (await image.toByteData(
                  format: ui.ImageByteFormat.png,
                ))!.buffer.asUint8List();
                await Directory('evidence/v5-board').create(recursive: true);
                await File(
                  'evidence/v5-board/${perspective ? '3d' : '2d'}-${extended ? 'extended' : 'basic'}-${fullscreen ? 'fullscreen' : 'compact'}.png',
                ).writeAsBytes(png);
              }
              image.dispose();
              return center;
            }))!;
          }

          await check();
          update(() => fullscreen = true);
          await tester.pump();
          await check();
          controller.move(0, -1);
          await tester.pump();
          controller.move(0, 1);
          await tester.pump();
          await check();
          await tester.pumpWidget(const SizedBox());
          controller.dispose();
        },
      );
    }
  }
}
