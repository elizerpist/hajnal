import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide WaterTile;
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/domain/water_view_data.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/reward_page.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

import 'support/board_test_helpers.dart';

Future<void> _tap(WidgetTester tester, Finder finder) async {
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  expect(finder.hitTestable(), findsOneWidget);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('compact 3D 2x cinema screen opens and preserves camera', (
    tester,
  ) async {
    ForestCatalog.invalidate();
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = HajnalDatabase(NativeDatabase.memory());
    final repo = WaterBoardRepository(db);
    await repo.load();
    await db.customStatement(
      'INSERT INTO water_milestones (key, "column", "row", size, reached) VALUES (?, ?, ?, ?, ?)',
      ['lookout', 2, 8, 1, 1],
    );
    await db.customStatement(
      'INSERT INTO water_milestones (key, "column", "row", size, reached) VALUES (?, ?, ?, ?, ?)',
      ['garden_cinema', 6, 6, 3, 0],
    );
    for (var i = 0; i < 3; i++) {
      await repo.add(TileType.straight);
    }
    for (final x in [3, 4, 5]) {
      expect(await repo.place(x, 8, TileType.straight, 0), PlaceResult.placed);
    }
    await repo.setPerspective(true);
    await repo.setStationCardsVisible(false);
    final controller = WaterController(repo);
    await tester.pumpWidget(
      MaterialApp(home: WaterPage(controller: controller)),
    );
    await waitForWaterBoard(tester);
    expect(controller.canOpenCinema, isTrue);
    await _tap(tester, find.byTooltip('Nagyítás'));
    await _tap(tester, find.byTooltip('Nagyítás'));
    expect(controller.zoom, 2);
    await _tap(
      tester,
      find.widgetWithText(OutlinedButton, 'Kertmozi mutatása'),
    );
    final board = find.byType(WaterBoardView);
    await tester.ensureVisible(board);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey(('station-card', 'garden_cinema'))),
      findsNothing,
    );
    final camera = tester.widget<WaterBoardView>(board).frame!.camera;
    final catalog = await tester.runAsync(ForestCatalog.load);
    final surface = catalog!.artworks['garden_cinema_3x3']!.screenSurface!;
    final sprite = catalog.sprites[surface.sprite]!;
    final worldPin = const Offset(6, 6) + surface.worldPin / 128;
    final point =
        camera.project(worldPin) +
        (const Offset(90, 56) - sprite.pin) *
            surface.scale *
            camera.uprightScale(worldPin);
    expect(camera.viewport.contains(point), isTrue);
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
    expect(controller.origin, origin);
    expect(controller.zoom, 2);
    expect(controller.state!.perspective, isTrue);
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
    await db.close();
  });
}
