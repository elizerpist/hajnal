import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';

class _Store implements WaterBoardStore {
  _Store(this.state);
  final WaterState state;
  @override
  Future<WaterState> load() async => state;
  @override
  Future<void> add(TileType type) async {}
  @override
  Future<StationDeploymentResult> deployResult(
    Cell? preview, {
    int? expectedRevision,
    int size = 1,
  }) async => StationDeploymentResult(
    false,
    expectedRevision ?? 0,
    null,
    failure: StationDeploymentFailure.noFootprint,
  );
  @override
  Future<Cell?> deploy(
    Cell? preview, {
    int? expectedRevision,
    int size = 1,
  }) async => null;
  @override
  Future<void> markRewardShown() async {}
  @override
  Future<PlaceResult> place(
    int column,
    int row,
    TileType type,
    int turns, {
    int? expectedRevision,
  }) async => PlaceResult.invalid;
  @override
  Future<bool> reclaim(List<WaterTile> expected) async => false;
  @override
  Future<bool> reset(int expectedRevision) async => false;
  @override
  Future<void> setPerspective(bool perspective) async {}
}

WaterState _state(int size, bool perspective, bool extended, bool reached) {
  final x = size == 1 ? 8 : 9;
  return WaterState(
    {for (final type in TileType.values) type: 5},
    [
      for (final col in [5, 6, 7])
        WaterTile(
          col,
          6,
          TileType.straight,
          0,
          variantId: 'straight_meadow',
          visualSeed: col,
        ),
      WaterTile(
        x,
        7,
        TileType.straight,
        1,
        variantId: 'straight_gorge',
        visualSeed: 11,
      ),
      WaterTile(
        x,
        8,
        TileType.straight,
        1,
        variantId: 'straight_pines',
        visualSeed: 12,
      ),
    ],
    perspective: perspective,
    extended: extended,
    stations: {
      'lookout': const StationState('lookout', Cell(4, 6), 1, true),
      'garden_cinema': StationState(
        'garden_cinema',
        size == 1 ? const Cell(8, 6) : const Cell(8, 5),
        size,
        reached,
      ),
      'holdsteg': StationState('holdsteg', Cell(x, 9), size, reached),
    },
    earnedRewards: {'rambo_panda', 'holdsteg_nagy_fogas'},
  );
}

void main() {
  for (final size in [1, 2]) {
    for (final perspective in [false, true]) {
      for (final extended in [false, true]) {
        testWidgets(
          '$size × $size ${perspective ? '3D' : '2D'} ${extended ? 'extended' : 'basic'} cards and first moved frame',
          (tester) async {
            final semantics = tester.ensureSemantics();
            final opened = <String>[];
            BuildContext? preloadContext;
            await tester.pumpWidget(
              MaterialApp(
                home: Builder(
                  builder: (context) {
                    preloadContext = context;
                    return const SizedBox();
                  },
                ),
              ),
            );
            await tester.runAsync(() async {
              final catalog = await ForestCatalog.load();
              await prepareForestAssets(preloadContext!, catalog);
            });
            final controller = WaterController(
              _Store(_state(size, perspective, extended, true)),
            );
            await controller.refresh();
            controller.move(1, 1);
            await tester.pumpWidget(
              MaterialApp(
                home: Scaffold(
                  body: Center(
                    child: SizedBox(
                      width: 350,
                      child: AnimatedBuilder(
                        animation: controller,
                        builder: (context, _) => WaterBoardView(
                          controller: controller,
                          onOpenCinema: () => opened.add('screen'),
                          onOpenStation: (station, _) => opened.add(station),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
            // Allow the real asynchronous asset load to complete before testing
            // the first frame after a camera move. No delay is used for the move.
            for (
              var attempt = 0;
              attempt < 1500 &&
                  find.byKey(const Key('forest-ground')).evaluate().isEmpty;
              attempt++
            ) {
              await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 10)),
              );
              await tester.pump();
            }
            expect(find.byKey(const Key('forest-ground')), findsOneWidget);
            for (final station in ['lookout', 'garden_cinema', 'holdsteg']) {
              final finder = find.byKey(
                ValueKey(('station-card-semantics', station)),
              );
              expect(finder, findsOneWidget, reason: station);
              final node = tester.getSemantics(finder);
              expect(
                node.getSemanticsData().hasAction(SemanticsAction.tap),
                isTrue,
                reason: station,
              );
              await tester.tapAt(tester.getCenter(finder));
              await tester.pump();
              expect(opened.last, station);
            }
            final screen = find.bySemanticsLabel(
              'Kertmozi, Rambópanda megnyitása',
            );
            expect(screen, findsOneWidget);
            final screenRect = tester.getRect(screen);
            for (final station in ['lookout', 'garden_cinema', 'holdsteg']) {
              expect(
                tester
                    .getRect(
                      find.byKey(ValueKey(('station-card-semantics', station))),
                    )
                    .overlaps(screenRect),
                isFalse,
              );
            }
            await tester.tapAt(screenRect.center);
            await tester.pump();
            expect(opened.last, 'screen');
            final board = tester.getRect(find.byKey(const Key('water-board')));
            final proj = perspective
                ? BoardProjection.perspective()
                : BoardProjection.flat();
            for (final cell in controller.targets.keys.where(
              controller.visible,
            )) {
              final center =
                  proj.project(
                        Offset(
                          (cell.column - controller.origin.column + .5) / 7,
                          (cell.row - controller.origin.row + .5) / 7,
                        ),
                      ) *
                      board.width +
                  board.topLeft;
              for (final station in ['lookout', 'garden_cinema', 'holdsteg']) {
                expect(
                  tester
                      .getRect(
                        find.byKey(
                          ValueKey(('station-card-semantics', station)),
                        ),
                      )
                      .contains(center),
                  isFalse,
                );
              }
            }
            controller.move(-1, 0);
            await tester.pump();
            for (final station in ['lookout', 'garden_cinema', 'holdsteg']) {
              expect(
                find.byKey(ValueKey(('station-card-semantics', station))),
                findsOneWidget,
              );
            }
            semantics.dispose();
            await tester.pumpWidget(const SizedBox());
            await controller.close();
            controller.dispose();
          },
        );
      }
    }
  }
}
