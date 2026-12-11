import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide WaterTile;
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/reward_page.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

import 'support/board_test_helpers.dart';

Future<void> _tap(WidgetTester tester, Finder finder) async {
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _boardCell(
  WidgetTester tester,
  WaterController controller,
  Cell cell,
) async {
  // Center the intended cell without changing the selected zoom or projection.
  controller.move(
    cell.column - 3 - controller.origin.column,
    cell.row - 3 - controller.origin.row,
  );
  await tester.pumpAndSettle();
  await waitForWaterBoard(tester, complete: true);
  final board = find.byType(WaterBoardView);
  final camera = tester.widget<WaterBoardView>(board).frame!.camera;
  final point = camera.project(Offset(cell.column + .5, cell.row + .5));
  expect(
    camera.cellAt(point),
    cell,
    reason: 'cell must be visible and outside HUD',
  );
  await tester.tapAt(tester.getTopLeft(board) + point);
  await tester.pumpAndSettle();
  await waitForWaterBoard(tester, complete: true);
}

void main() {
  for (final perspective in [false, true]) {
    for (final zoom in [1.0, 1.5, 2.0]) {
      testWidgets(
        'full UI build, delete and open cinema at $zoom× 3D=$perspective',
        (tester) async {
          rootBundle.evict(forestCatalogAsset);
          tester.view.physicalSize = const Size(412, 892);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final db = HajnalDatabase(NativeDatabase.memory());
          final root = StationFootprint(const Cell(4, 6), 1, key: 'lookout');
          final index = PathRules.cinemaCandidates(
            [],
            milestone: gardenCinema,
            size: 1,
            stations: [root],
          ).indexOf(const Cell(8, 6));
          expect(index, greaterThanOrEqualTo(0));
          final repo = WaterBoardRepository(
            db,
            choose: (count) {
              expect(index, lessThan(count));
              return index;
            },
          );
          await repo.load();
          await db.customStatement(
            'INSERT INTO water_milestones (key, "column", "row", size, reached) VALUES (?, ?, ?, ?, ?)',
            ['lookout', 4, 6, 1, 1],
          );
          final controller = WaterController(repo);
          await tester.pumpWidget(
            MaterialApp(home: WaterPage(controller: controller)),
          );
          await waitForWaterBoard(tester, complete: true);
          await _tap(tester, find.byTooltip('Teljes képernyős térkép'));
          await waitForWaterBoard(tester, complete: true);
          if (perspective) {
            await _tap(tester, find.byTooltip('2D, váltás 3D-re'));
          }
          while (controller.zoom < zoom) {
            await _tap(tester, find.byTooltip('Nagyítás'));
          }
          await _tap(tester, find.byTooltip('Képkártyák elrejtése'));
          await waitForWaterBoard(tester, complete: true);
          controller.move(-10, -10);
          await tester.pumpAndSettle();
          final unfocused = controller.origin;
          await _tap(tester, find.byTooltip('Kilátó'));
          expect(
            controller.origin,
            isNot(unfocused),
            reason: 'existing station button moves focus',
          );
          expect(controller.zoom, zoom);
          await _tap(tester, find.byTooltip('Kertmozi'));
          await _tap(tester, find.widgetWithText(OutlinedButton, '1×1'));
          await waitForWaterBoard(tester, complete: true);
          expect(
            (await repo.load()).stations['garden_cinema']?.anchor,
            const Cell(8, 6),
          );
          expect(controller.zoom, zoom);

          Future<void> place(Cell cell) async {
            await _tap(tester, find.byTooltip('+1 lapka'));
            await _boardCell(tester, controller, cell);
            expect(controller.target, cell);
            await _tap(tester, find.text('Lerakás'));
            await waitForWaterBoard(tester, complete: true);
            expect(
              (await repo.load()).tiles.any(
                (t) => t.column == cell.column && t.row == cell.row,
              ),
              isTrue,
            );
            expect(controller.zoom, zoom);
          }

          for (final x in [5, 6, 7]) {
            await place(Cell(x, 6));
          }
          expect(
            (await repo.load()).stations['garden_cinema']!.reached,
            isTrue,
          );
          await _boardCell(tester, controller, const Cell(6, 6));
          expect(controller.placedSelection?.cell, const Cell(6, 6));
          await _tap(tester, find.text('Törlés'));
          await waitForWaterBoard(tester, complete: true);
          expect(
            (await repo.load()).tiles.any((t) => t.column == 6 && t.row == 6),
            isFalse,
          );
          expect(
            (await repo.load()).stations['garden_cinema']!.reached,
            isFalse,
          );
          await _boardCell(tester, controller, const Cell(6, 6));
          expect(controller.target, const Cell(6, 6));
          await _tap(tester, find.text('Lerakás'));
          await waitForWaterBoard(tester, complete: true);
          expect(
            (await repo.load()).stations['garden_cinema']!.reached,
            isTrue,
          );
          await _tap(tester, find.byTooltip('Kertmozi'));
          expect(controller.zoom, zoom);
          final board = find.byType(WaterBoardView);
          final camera = tester.widget<WaterBoardView>(board).frame!.camera;
          const anchor = Offset(8, 6);
          const photo = Offset(62, 33);
          final point = perspective
              ? camera.uprightPoint(anchor, const Offset(64, 64), photo)
              : camera.project(anchor + photo / 128);
          expect(
            camera.viewport.contains(point),
            isTrue,
            reason: 'cinema screen should be visible after station focus',
          );
          expect(camera.occlusions.any((r) => r.contains(point)), isFalse);
          final origin = controller.origin;
          await tester.tapAt(tester.getTopLeft(board) + point);
          await tester.pumpAndSettle();
          expect(find.byType(RewardPage), findsOneWidget);
          expect(
            tester.widget<RewardPage>(find.byType(RewardPage)).asset,
            gardenCinema.media.single.asset,
          );
          await _tap(tester, find.byTooltip('Vissza'));
          expect(find.byType(RewardPage), findsNothing);
          expect(controller.origin, origin);
          expect(controller.zoom, zoom);
          expect(controller.state!.perspective, perspective);
          await tester.pumpWidget(const SizedBox());
          await controller.close();
          controller.dispose();
          await db.close();
        },
      );
    }
  }
}
