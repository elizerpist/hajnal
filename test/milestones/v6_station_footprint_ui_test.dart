import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

import 'support/board_test_helpers.dart';

void main() {
  testWidgets(
    'all nine cells select and delete the same 3x3 station through the board',
    (tester) async {
      rootBundle.evict(forestCatalogAsset);
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = HajnalDatabase(NativeDatabase.memory());
      final repo = WaterBoardRepository(db);
      await repo.load();
      await db.customStatement(
        'UPDATE water_game SET show_station_cards = 0 WHERE id = 1',
      );
      Future<void> putStation() async {
        await db.customStatement(
          'INSERT INTO water_milestones (key, "column", "row", size, reached) VALUES (?, ?, ?, ?, ?)',
          ['vampirkastely', 5, 5, 3, 0],
        );
      }

      await putStation();
      final controller = WaterController(repo);
      await tester.pumpWidget(
        MaterialApp(home: WaterPage(controller: controller)),
      );
      await waitForWaterBoard(tester, complete: true);
      await tester.tap(find.byTooltip('Teljes képernyős térkép'));
      await tester.pumpAndSettle();
      await waitForWaterBoard(tester, complete: true);
      for (var y = 5; y < 8; y++) {
        for (var x = 5; x < 8; x++) {
          final board = find.byType(WaterBoardView);
          final camera = tester.widget<WaterBoardView>(board).frame!.camera;
          final world = Offset(x + .5, y + .5);
          final local = camera.project(world);
          expect(
            camera.cellAt(local),
            Cell(x, y),
            reason: 'cell $x,$y reachable',
          );
          await tester.tapAt(tester.getTopLeft(board) + local);
          await tester.pumpAndSettle();
          expect(
            controller.placedSelection?.station?.key,
            'vampirkastely',
            reason: 'cell $x,$y',
          );
          expect(controller.placedSelection?.cell, const Cell(5, 5));
          expect(controller.placedSelection?.size, 3);
          expect(find.text('Törlés'), findsOneWidget);
          await tester.tap(find.text('Törlés'));
          await tester.pumpAndSettle();
          expect(
            (await repo.load()).stations.containsKey('vampirkastely'),
            isFalse,
            reason: 'deleting from $x,$y',
          );
          expect(controller.placedSelection, isNull);
          if (x != 7 || y != 7) {
            await putStation();
            await controller.refresh();
            await tester.pumpAndSettle();
            await waitForWaterBoard(tester, complete: true);
          }
        }
      }
      await tester.pumpWidget(const SizedBox());
      await controller.close();
      controller.dispose();
      await db.close();
    },
  );
}
