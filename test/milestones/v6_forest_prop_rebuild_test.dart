import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';

import 'support/board_test_helpers.dart';

class _Board implements WaterBoardStore {
  _Board(this.perspective);
  final bool perspective;
  @override
  Future<WaterState> load() async => WaterState(
    {},
    const [WaterTile(6, 6, TileType.straight, 0, variantId: 'straight_pines')],
    extended: true,
    perspective: perspective,
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  for (final perspective in [false, true]) {
    testWidgets(
      'a visible upright SVG survives camera move and zoom in ${perspective ? '3D' : '2D'}',
      (tester) async {
        await tester.pumpWidget(const MaterialApp(home: SizedBox()));
        final catalog = (await tester.runAsync(() async {
          final result = await ForestCatalog.load();
          await prepareForestAssets(
            tester.element(find.byType(SizedBox)),
            result,
          );
          return result;
        }))!;
        final prop = catalog.artworks['straight_pines']!.props.first;
        final sprite = catalog.sprites[prop.sprite]!;
        final pin = prop.point + const Offset(6 * 128, 6 * 128);
        final key = ValueKey('forest-prop-${sprite.asset}-${pin.dx}-${pin.dy}');
        final controller = WaterController(_Board(perspective));
        await controller.refresh();
        var actualBuilds = 0;
        final previous = debugOnRebuildDirtyWidget;
        debugOnRebuildDirtyWidget = (element, builtOnce) {
          previous?.call(element, builtOnce);
          if (element.widget is SvgPicture) {
            element.visitAncestorElements((ancestor) {
              if (ancestor.widget.key == key) {
                actualBuilds++;
                return false;
              }
              return true;
            });
          }
        };
        addTearDown(() => debugOnRebuildDirtyWidget = previous);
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
        await waitForWaterBoard(tester);
        expect(find.byKey(key), findsOneWidget);
        expect(
          actualBuilds,
          greaterThan(0),
          reason: 'initial actual SVG build is observed',
        );
        var bounds = tester.getRect(find.byKey(key));
        actualBuilds = 0;
        controller.move(1, 0);
        await tester.pump();
        expect(find.byKey(key), findsOneWidget);
        final moved = tester.getRect(find.byKey(key));
        expect(
          moved,
          isNot(bounds),
          reason: 'the projected prop follows the camera',
        );
        expect(
          actualBuilds,
          0,
          reason: 'movement only changes prop projection',
        );
        bounds = moved;
        controller.zoomIn();
        await tester.pump();
        expect(find.byKey(key), findsOneWidget);
        final zoomed = tester.getRect(find.byKey(key));
        expect(
          zoomed,
          isNot(bounds),
          reason: 'the projected prop follows zoom',
        );
        expect(actualBuilds, 0, reason: 'zoom only changes prop projection');
        final priorOrigin = controller.origin;
        controller.move(9, 0);
        await tester.pump();
        expect(
          find.byKey(key),
          findsNothing,
          reason: 'offscreen props are culled',
        );
        controller.move(priorOrigin.column - controller.origin.column, 0);
        await tester.pump();
        expect(
          find.byKey(key),
          findsOneWidget,
          reason: 'returning props are shown',
        );
        expect(tester.getRect(find.byKey(key)), zoomed);
        await tester.pumpWidget(const SizedBox());
        await controller.close();
        controller.dispose();
      },
    );
  }
}
