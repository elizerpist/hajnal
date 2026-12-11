import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

import 'support/board_test_helpers.dart';

class _Board implements WaterBoardStore {
  _Board(this.extended, this.perspective);
  final bool extended;
  final bool perspective;
  @override
  Future<WaterState> load() async => WaterState(
    {TileType.straight: 2, TileType.curve: 1, TileType.tee: 0},
    [],
    extended: extended,
    perspective: perspective,
    stations: const {'lookout': StationState('lookout', Cell(4, 6), 1, true)},
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  for (final extended in [false, true]) {
    for (final perspective in [false, true]) {
      testWidgets(
        'camera changes do not rebuild fullscreen station or stock controls: extended=$extended 3D=$perspective',
        (tester) async {
          rootBundle.evict(forestCatalogAsset);
          tester.view.physicalSize = const Size(412, 892);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final controller = WaterController(_Board(extended, perspective));
          await tester.pumpWidget(
            MaterialApp(home: WaterPage(controller: controller)),
          );
          await waitForWaterBoard(tester, complete: true);
          await tester.tap(find.byTooltip('Teljes képernyős térkép'));
          await tester.pumpAndSettle();
          await waitForWaterBoard(tester, complete: true);
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 200)),
          );
          await tester.pumpAndSettle();
          final stationNames = controller.stationNames.values.toSet();
          final stockNames = {'Egyenes ×2', 'Kanyar ×1', 'Elágazás ×0'};
          for (final name in [...stationNames, ...stockNames]) {
            expect(
              find.byTooltip(name),
              findsOneWidget,
              reason: 'observe actual control $name',
            );
          }
          var stationBuilds = 0;
          var stockBuilds = 0;
          final previous = debugOnRebuildDirtyWidget;
          debugOnRebuildDirtyWidget = (element, builtOnce) {
            previous?.call(element, builtOnce);
            final widget = element.widget;
            if (widget is IconButton) {
              if (stationNames.contains(widget.tooltip)) stationBuilds++;
              if (stockNames.contains(widget.tooltip)) stockBuilds++;
            }
          };
          addTearDown(() => debugOnRebuildDirtyWidget = previous);
          final origin = controller.origin;
          controller.move(1, 0);
          await tester.pump();
          expect(controller.origin.column, origin.column + 1);
          final move = (stationBuilds, stockBuilds);
          stationBuilds = 0;
          stockBuilds = 0;
          controller.zoomIn();
          await tester.pump();
          expect(controller.zoom, 1.5);
          final zoom = (stationBuilds, stockBuilds);
          stationBuilds = 0;
          stockBuilds = 0;
          await controller.refresh();
          await tester.pumpAndSettle();
          expect(
            stationBuilds,
            greaterThan(0),
            reason:
                'positive control must observe actual station button builds',
          );
          expect(
            stockBuilds,
            greaterThan(0),
            reason: 'positive control must observe actual stock button builds',
          );
          debugOnRebuildDirtyWidget = previous;
          await tester.pumpWidget(const SizedBox());
          await controller.close();
          controller.dispose();
          expect(
            move,
            (0, 0),
            reason:
                'camera movement station/stock widget builds: $move; zoom: $zoom',
          );
          expect(zoom, (
            0,
            0,
          ), reason: 'zoom station/stock widget builds: $zoom');
        },
      );
    }
  }
}
