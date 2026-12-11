import 'support/board_test_helpers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';

class _Store implements WaterBoardStore {
  _Store(this.cinemaSize, this.perspective, this.reached);
  final int cinemaSize;
  final bool perspective, reached;
  @override
  Future<WaterState> load() async => WaterState(
    {for (final type in TileType.values) type: 2},
    const [
      WaterTile(5, 6, TileType.straight, 0),
      WaterTile(6, 6, TileType.straight, 0),
      WaterTile(7, 6, TileType.straight, 0),
    ],
    cinema: cinemaSize == 1 ? const Cell(8, 6) : const Cell(8, 5),
    cinemaSize: cinemaSize,
    perspective: perspective,
    reached: reached,
    stations: {
      'lookout': const StationState('lookout', Cell(4, 6), 1, true),
      'garden_cinema': StationState(
        'garden_cinema',
        cinemaSize == 1 ? const Cell(8, 6) : const Cell(8, 5),
        cinemaSize,
        reached,
      ),
    },
    rewardEarned: true,
  );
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

void main() {
  ForestCatalog? prepared;
  for (final size in [1, 2]) {
    for (final perspective in [false, true]) {
      testWidgets(
        '$size x $size ${perspective ? '3D' : '2D'}: screen tap requires current arrival',
        (tester) async {
          final semantics = tester.ensureSemantics();
          var opened = 0;
          if (prepared == null) {
            await tester.pumpWidget(const MaterialApp(home: SizedBox()));
            prepared = await tester.runAsync(() async {
              final catalog = await ForestCatalog.load();
              await prepareForestAssets(
                tester.element(find.byType(SizedBox).first),
                catalog,
              );
              return catalog;
            });
          }
          Future<WaterController> show(bool reached) async {
            final controller = WaterController(
              _Store(size, perspective, reached),
            );
            await controller.refresh();
            controller.move(1, 0); // viewport (4,3)
            await tester.pumpWidget(
              MaterialApp(
                home: Scaffold(
                  body: Center(
                    child: SizedBox(
                      width: 350,
                      child: WaterBoardView(
                        controller: controller,
                        onOpenCinema: () => opened++,
                        preparedCatalog: prepared,
                      ),
                    ),
                  ),
                ),
              ),
            );
            await waitForWaterBoard(tester);
            return controller;
          }

          final locked = await show(false);
          final board = tester.getRect(find.byKey(const Key('water-board')));
          final anchor = size == 1
              ? const Offset(4 / 7, 3 / 7)
              : const Offset(4 / 7, 2 / 7);
          final pin = size == 1 ? const Offset(64, 64) : const Offset(141, 123);
          final photoCenter = size == 1
              ? const Offset(62, 33)
              : const Offset(141, 73);
          final projection = perspective
              ? BoardProjection.perspective()
              : BoardProjection.flat();
          final center = perspective
              ? projection.uprightPoint(anchor, pin, photoCenter, board.width)
              : (anchor * 7 + photoCenter / 128) * (board.width / 7);
          await tester.tapAt(board.topLeft + center);
          await tester.pumpAndSettle();
          expect(opened, 0);
          expect(
            find.bySemanticsLabel('Kertmozi, a kép zárolva'),
            findsOneWidget,
          );
          await locked.close();
          locked.dispose();
          final active = await show(true);
          await tester.tapAt(board.topLeft + center);
          await tester.pumpAndSettle();
          expect(opened, 1);
          expect(
            find.bySemanticsLabel('Kertmozi, Rambópanda megnyitása'),
            findsOneWidget,
          );
          // A neighboring target must select the road, not open the image.
          final east = size == 1
              ? const Offset(5.5, 3.5)
              : const Offset(6.5, 2.5);
          final projected = projection.project(east / 7) * board.width;
          await tester.tapAt(board.topLeft + projected);
          await tester.pumpAndSettle();
          expect(opened, 1);
          expect(
            active.target,
            size == 1 ? const Cell(9, 6) : const Cell(10, 5),
          );
          semantics.dispose();
          await tester.pumpWidget(const SizedBox());
          await active.close();
          active.dispose();
        },
      );
    }
  }
}
