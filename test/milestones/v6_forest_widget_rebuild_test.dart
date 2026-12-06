import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';

import 'support/board_test_helpers.dart';
import 'support/road_pixel_assertions.dart';

class _Board implements WaterBoardStore {
  _Board(this.state);
  WaterState state;
  @override
  Future<WaterState> load() async => state;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

WaterState _state(bool perspective, {bool extra = false}) => WaterState(
  {},
  [
    for (var x = 2; x < (extra ? 9 : 8); x++)
      WaterTile(x, 6, TileType.straight, 0, variantId: 'straight_meadow'),
  ],
  stations: const {'lookout': StationState('lookout', Cell(1, 6), 1, true)},
  perspective: perspective,
  extended: true,
);

void main() {
  for (final perspective in [false, true]) {
    testWidgets(
      'camera retains forest geometry and real road pixels in ${perspective ? '3D' : '2D'}',
      (tester) async {
        final board = _Board(_state(perspective));
        final controller = WaterController(board);
        await controller.refresh();
        final boundary = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: RepaintBoundary(
                key: boundary,
                child: SizedBox.square(
                  dimension: 350,
                  child: ListenableBuilder(
                    listenable: Listenable.merge([
                      controller,
                      controller.cameraChanges,
                    ]),
                    builder: (context, child) => WaterBoardView(
                      controller: controller,
                      onOpenCinema: () {},
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await waitForWaterBoard(tester);
        ForestGround ground() => tester.widget(find.byType(ForestGround));
        final originalGeometry = ground().geometry;
        final before = ground().camera!.project(const Offset(6.5, 6.5));
        expect(await hasRoadPixel(tester, boundary, before), isTrue);
        controller.move(1, 0);
        await tester.pump();
        final moved = ground().camera!.project(const Offset(6.5, 6.5));
        expect(moved, isNot(before));
        expect(identical(ground().geometry, originalGeometry), isTrue);
        expect(await hasRoadPixel(tester, boundary, moved), isTrue);
        controller.zoomIn();
        await tester.pump();
        final zoomed = ground().camera!.project(const Offset(6.5, 6.5));
        expect(zoomed, isNot(moved));
        expect(identical(ground().geometry, originalGeometry), isTrue);
        expect(await hasRoadPixel(tester, boundary, zoomed), isTrue);
        board.state = _state(perspective, extra: true);
        await controller.refresh();
        await tester.pump();
        final newRoad = ground().camera!.project(const Offset(8.5, 6.5));
        expect(identical(ground().geometry, originalGeometry), isFalse);
        expect(await hasRoadPixel(tester, boundary, newRoad), isTrue);
        await tester.pumpWidget(const SizedBox());
        await controller.close();
        controller.dispose();
      },
    );
  }
}
