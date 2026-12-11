import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/map_artwork_theme.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';
import 'support/board_test_helpers.dart';
import 'support/osveny_fixture.dart';

void main() {
  testWidgets(
    'cold UI theme publication includes an unseen distinct station template',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = WaterController(
        OsvenyMemoryStore(
          WaterState(
            {},
            const [],
            stations: const {
              'lookout': StationState('lookout', Cell(2, 7), 1, true),
              'kockavolgy': StationState('kockavolgy', Cell(11, 0), 3, false),
            },
            extended: true,
            showStationCards: false,
          ),
        ),
      );
      await controller.refresh();
      controller.zoomIn();
      controller.zoomIn();
      await tester.pumpWidget(
        MaterialApp(
          home: WaterPage(controller: controller, usePreparedTerrain: false),
        ),
      );
      await waitForWaterBoard(tester);
      final original = tester.widget<ForestGround>(find.byType(ForestGround));
      expect(
        original.geometry.catalog.templateArchives!.containsKey(
          'kockavolgy_3x3',
        ),
        isFalse,
      );
      await tester.ensureVisible(find.text('Alkony'));
      await tester.tap(find.text('Alkony'));
      for (var i = 0; i < 1200; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump();
        if (tester.widget<WaterBoardView>(find.byType(WaterBoardView)).theme ==
            MapArtworkTheme.dusk) {
          break;
        }
      }
      expect(
        tester.widget<WaterBoardView>(find.byType(WaterBoardView)).theme,
        MapArtworkTheme.dusk,
      );
      final ground = tester.widget<ForestGround>(find.byType(ForestGround));
      expect(
        ground.geometry.catalog.templateArchives!.containsKey('kockavolgy_3x3'),
        isTrue,
      );
      expect(ground.shoreGeometry!.pieces, hasLength(2));
      expect(ground.svgPictures!.duskMaterials, isNotNull);
      await tester.pumpWidget(const SizedBox());
      await controller.close();
      controller.dispose();
    },
  );
}
