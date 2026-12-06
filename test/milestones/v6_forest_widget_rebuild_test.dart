import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';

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
      'camera changes retain real forest SVG widgets in ${perspective ? '3D' : '2D'}',
      (tester) async {
        await tester.pumpWidget(const MaterialApp(home: SizedBox()));
        final catalog = (await tester.runAsync(() async {
          final catalog = await ForestCatalog.load();
          await prepareForestAssets(
            tester.element(find.byType(SizedBox)),
            catalog,
          );
          return catalog;
        }))!;
        final board = _Board(_state(perspective));
        final controller = WaterController(board);
        await controller.refresh();
        var svgBuilds = 0;
        final oldCallback = debugOnRebuildDirtyWidget;
        debugOnRebuildDirtyWidget = (element, builtOnce) {
          oldCallback?.call(element, builtOnce);
          if (element.widget is SvgPicture &&
              element.findAncestorWidgetOfExactType<ForestGround>() != null) {
            svgBuilds++;
          }
        };
        addTearDown(() => debugOnRebuildDirtyWidget = oldCallback);
        await tester.pumpWidget(
          MaterialApp(
            home: Center(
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
                    preparedCatalog: catalog,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          svgBuilds,
          greaterThan(6),
          reason: 'measure real SVG builds in a populated forest',
        );
        final before = tester
            .widget<ForestGround>(find.byType(ForestGround))
            .camera!
            .project(const Offset(6, 6));
        svgBuilds = 0;
        controller.move(1, 0);
        await tester.pump();
        final moved = tester
            .widget<ForestGround>(find.byType(ForestGround))
            .camera!
            .project(const Offset(6, 6));
        expect(moved, isNot(before));
        expect(
          svgBuilds,
          0,
          reason: 'camera movement must not rebuild the static forest',
        );
        controller.zoomIn();
        await tester.pump();
        final zoomed = tester
            .widget<ForestGround>(find.byType(ForestGround))
            .camera!
            .project(const Offset(6, 6));
        expect(zoomed, isNot(moved));
        expect(
          svgBuilds,
          0,
          reason: 'camera zoom must not rebuild the static forest',
        );
        board.state = _state(perspective, extra: true);
        await controller.refresh();
        await tester.pumpAndSettle();
        expect(
          svgBuilds,
          greaterThan(0),
          reason:
              'changing forest content must invalidate the cached widget tree',
        );
        await tester.pumpWidget(const SizedBox());
        await controller.close();
        controller.dispose();
      },
    );
  }
}
