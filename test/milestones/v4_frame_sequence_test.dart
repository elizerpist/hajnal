import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/presentation/board_frame.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

class _FixtureStore implements WaterBoardStore {
  @override
  Future<WaterState> load() async => WaterState(
    {TileType.straight: 4, TileType.curve: 4, TileType.tee: 4},
    const [
      WaterTile(5, 6, TileType.straight, 0),
      WaterTile(6, 6, TileType.tee, 0),
      WaterTile(6, 7, TileType.curve, 1),
      WaterTile(7, 7, TileType.curve, 3),
      WaterTile(7, 8, TileType.straight, 1),
    ],
    stations: const {'lookout': StationState('lookout', Cell(4, 6), 1, true)},
    perspective: true,
    revision: 5,
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  for (final cold in [true, false]) {
    testWidgets(
      '3D world pixels on entering and rapid return (${cold ? 'cold' : 'warm'})',
      (tester) async {
        await tester.runAsync(() async {
          final font = FontLoader('Roboto')
            ..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf'));
          final icons = FontLoader('MaterialIcons')
            ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
          await font.load();
          await icons.load();
        });
        tester.view.physicalSize = const Size(412, 1100);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        svg.cache.clear();
        await tester.pumpWidget(const MaterialApp(home: SizedBox()));
        await tester.runAsync(() async {
          final catalog = await ForestCatalog.load();
          await prepareForestAssets(
            tester.element(find.byType(SizedBox).first),
            catalog,
          );
        });
        final controller = WaterController(_FixtureStore());
        final key = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: MaterialApp(
              theme: hajnalTheme(),
              home: WaterPage(controller: controller),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (
          var i = 0;
          i < 400 && find.byKey(const Key('water-board')).evaluate().isEmpty;
          i++
        ) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump();
        }
        expect(find.byKey(const Key('water-board')), findsOneWidget);
        expect(
          controller.state!.tiles.map((t) => PathRules.mask(t.type, t.turns)),
          [10, 14, 3, 12, 5],
        );
        Future<void> checkFrame(String phase) async {
          final board = tester.getRect(find.byKey(const Key('water-board')));
          final frame = BoardFrame.capture(controller, board.width);
          final target = frame.visibleTargets.singleWhere(
            (t) => t.cell == const Cell(7, 9),
          );
          final projection = BoardProjection.perspective();
          final actual = await tester.runAsync(() async {
            final image =
                await (key.currentContext!.findRenderObject()!
                        as RenderRepaintBoundary)
                    .toImage();
            final rgba = (await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            ))!.buffer.asUint8List();
            List<int> pixel(Offset p) {
              final x = p.dx.floor(), y = p.dy.floor();
              if (x < 0 || y < 0 || x >= image.width || y >= image.height) {
                throw StateError('Sample outside image: $p');
              }
              final i = (y * image.width + x) * 4;
              return rgba.sublist(i, i + 4);
            }

            final center = pixel(target.center + board.topLeft);
            var outlineHits = 0;
            for (final metric in target.outline.computeMetrics()) {
              for (double d = 2; d < metric.length; d += 8) {
                final p =
                    metric.getTangentForOffset(d)!.position + board.topLeft;
                var hit = false;
                for (var dy = -1; dy <= 1; dy++) {
                  for (var dx = -1; dx <= 1; dx++) {
                    final at = p + Offset(dx.toDouble(), dy.toDouble());
                    if (at.dx < 0 ||
                        at.dy < 0 ||
                        at.dx >= image.width ||
                        at.dy >= image.height) {
                      continue;
                    }
                    final color = pixel(at);
                    if (color[0] < 145 && color[1] < 125 && color[2] > 145) {
                      hit = true;
                    }
                  }
                }
                if (hit) outlineHits++;
              }
            }
            final edges = <Map<String, Object>>[];
            for (final tile in controller.state!.tiles) {
              if (!controller.visible(Cell(tile.column, tile.row))) continue;
              const offsets = [
                Offset(.5, .08),
                Offset(.92, .5),
                Offset(.5, .92),
                Offset(.08, .5),
              ];
              for (var side = 0; side < 4; side++) {
                final local = offsets[side];
                final p =
                    projection.project(
                          Offset(
                            (tile.column -
                                    controller.origin.column +
                                    local.dx) /
                                7,
                            (tile.row - controller.origin.row + local.dy) / 7,
                          ),
                        ) *
                        board.width +
                    board.topLeft;
                edges.add({
                  'cell': [tile.column, tile.row],
                  'side': side,
                  'open':
                      (PathRules.mask(tile.type, tile.turns) & (1 << side)) !=
                      0,
                  'pixel': pixel(p),
                });
              }
            }
            image.dispose();
            return (center, outlineHits, edges);
          });
          expect(actual!.$1[0], lessThan(145), reason: '$phase plus');
          expect(actual.$1[2], greaterThan(145), reason: '$phase plus');
          expect(actual.$2, greaterThan(2), reason: '$phase dashed contour');
          for (final edge in actual.$3) {
            final color = edge['pixel'] as List<int>;
            final distance =
                (color[0] - 249).abs() +
                (color[1] - 232).abs() +
                (color[2] - 191).abs();
            if (edge['open'] as bool) {
              expect(
                distance,
                lessThan(12),
                reason:
                    '$phase open ${edge['cell']} side ${edge['side']} pixel $color',
              );
            } else {
              expect(
                distance,
                greaterThan(12),
                reason:
                    '$phase closed ${edge['cell']} side ${edge['side']} pixel $color',
              );
            }
          }
        }

        for (var i = 0; i < 3; i++) {
          await tester.tap(find.byTooltip('Nézet balra'));
          await tester.pump();
        }
        if (cold) {
          svg.cache.clear();
          PaintingBinding.instance.imageCache.clear();
        }
        await tester.tap(find.byTooltip('Nézet jobbra'));
        await tester.pump();
        await checkFrame('entry-first');
        await tester.pump(const Duration(milliseconds: 16));
        await checkFrame('entry-vsync-1');
        await tester.pump(const Duration(milliseconds: 16));
        await checkFrame('entry-vsync-2');
        await tester.pumpAndSettle();
        await checkFrame('entry-settled');
        await tester.tap(find.byTooltip('Nézet jobbra'));
        await tester.pump();
        await tester.tap(find.byTooltip('Nézet balra'));
        await tester.pump();
        await checkFrame('rapid-return-first');
        await tester.pump(const Duration(milliseconds: 16));
        await checkFrame('rapid-return-vsync-1');
        await tester.pump(const Duration(milliseconds: 16));
        await checkFrame('rapid-return-vsync-2');
        await tester.pumpAndSettle();
        await checkFrame('rapid-return-settled');
        await tester.pumpWidget(const SizedBox());
        await controller.close();
        controller.dispose();
      },
    );
  }
}
