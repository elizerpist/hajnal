import 'historical_board_fixture.dart';
import 'support/board_test_helpers.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:hajnal/features/milestones/presentation/reward_page.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

void main() {
  testWidgets(
    'station sizes are independent and engine switch keeps the ghost',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.runAsync(ForestCatalog.load);
      final db = HajnalDatabase(NativeDatabase.memory());
      await installHistoricalRoot(db);
      final store = WaterBoardRepository(db, choose: (_) => 0);
      await store.add(TileType.straight);
      final controller = WaterController(store);
      await tester.pumpWidget(
        MaterialApp(home: WaterPage(controller: controller)),
      );
      await tester.pumpAndSettle();
      await waitForWaterBoard(tester);
      controller.select(const Cell(5, 6));
      await tester.pump();
      await waitForWaterBoard(tester);
      expect(controller.target, const Cell(5, 6));
      expect(
        tester
            .widget<SegmentedButton<bool>>(find.byType(SegmentedButton<bool>))
            .onSelectionChanged,
        isNotNull,
      );
      await tester.tap(find.text('Basic'));
      await tester.pumpAndSettle();
      await waitForWaterBoard(tester);
      expect(controller.state!.extended, isFalse);
      expect(controller.target, const Cell(5, 6));
      final dock = find.text('Holdstég lerakása');
      await tester.ensureVisible(dock);
      await tester.tap(dock);
      await tester.pumpAndSettle();
      expect(find.text('1×1'), findsOneWidget);
      expect(find.text('2×2'), findsOneWidget);
      await tester.ensureVisible(find.text('2×2'));
      await tester.tap(find.text('2×2'));
      await tester.pumpAndSettle();
      await waitForWaterBoard(tester);
      expect(controller.state!.stations['holdsteg']?.size, 2);
      expect(controller.stationSize('garden_cinema'), 1);
      expect(find.text('Kertmozi lerakása'), findsOneWidget);
      expect(find.text('Holdstég mutatása'), findsOneWidget);
      await waitForWaterBoard(tester, complete: true);
      await tester.pumpWidget(const SizedBox());
      await controller.close();
      controller.dispose();
      await db.close();
    },
  );

  testWidgets(
    'image viewer preserves aspect ratio and supports the start SVG',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: RewardPage(
            asset: 'assets/artwork/onboarding/welcome.svg',
            title: 'Kilátó',
            isSvg: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SvgPicture), findsOneWidget);
      expect(find.text('Kilátó'), findsNothing);
      expect(find.byTooltip('Vissza'), findsOneWidget);
      await tester.pumpWidget(
        const MaterialApp(
          home: RewardPage(
            asset: 'assets/artwork/milestones/rewards/holdsteg_nagy_fogas.png',
            title: 'A nagy fogás',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('A nagy fogás'), findsNothing);
      final picture = tester.widget<Image>(find.byType(Image));
      expect(picture.fit, BoxFit.cover);
    },
  );

  testWidgets('station controls remain reachable at 320 dp with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = HajnalDatabase(NativeDatabase.memory());
    await installHistoricalRoot(db);
    final controller = WaterController(WaterBoardRepository(db));
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.4)),
          child: child!,
        ),
        home: WaterPage(controller: controller),
      ),
    );
    await tester.pumpAndSettle();
    await waitForWaterBoard(tester);
    final size = find.text('Holdstég lerakása');
    await tester.ensureVisible(size);
    await tester.tap(size);
    await tester.pumpAndSettle();
    final deploy = find.text('2×2');
    expect(deploy, findsOneWidget);
    await tester.ensureVisible(deploy);
    expect(tester.getRect(deploy).bottom, lessThanOrEqualTo(740));
    expect(tester.takeException(), isNull);
    await waitForWaterBoard(tester, complete: true);
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
    await db.close();
  });

  testWidgets('archive rewards are separate and do not unlock a new station', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(ForestCatalog.load);
    final db = HajnalDatabase(NativeDatabase.memory());
    await installHistoricalRoot(db);
    final store = WaterBoardRepository(db, choose: (_) => 0);
    await db.customStatement(
      "INSERT INTO water_rewards (key, shown) VALUES ('rambo_panda', 1), ('holdsteg_nagy_fogas', 0)",
    );
    await store.deployStation(moonDock.key, null);
    final controller = WaterController(store);
    await tester.pumpWidget(
      MaterialApp(home: WaterPage(controller: controller)),
    );
    await tester.pumpAndSettle();
    expect(controller.canOpenStation(moonDock.key), isFalse);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 2)),
    );
    await tester.pumpAndSettle();
    expect(
      (await store.load()).shownRewards,
      isNot(contains(moonDock.rewardKey)),
    );
    tester.widget<WaterBoardView>(find.byType(WaterBoardView)).onOpenStation!(
      'holdsteg',
      'holdsteg_nagy_fogas',
    );
    await tester.pumpAndSettle();
    expect(find.byType(RewardPage), findsNothing);
    final oldOrigin = controller.origin;
    final archive = find.text('A nagy fogás');
    await tester.ensureVisible(archive);
    await tester.pumpAndSettle();
    await tester.tap(archive);
    await tester.pumpAndSettle();
    for (
      var attempt = 0;
      attempt < 300 && find.byType(RewardPage).evaluate().isEmpty;
      attempt++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('A képet most nem sikerült megnyitni.'), findsNothing);
    expect(find.byType(RewardPage), findsOneWidget);
    expect(find.text('A nagy fogás'), findsNothing);
    expect(find.byTooltip('Vissza'), findsOneWidget);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 2)),
    );
    await tester.pumpAndSettle();
    expect((await store.load()).shownRewards, contains(moonDock.rewardKey));
    await tester.tap(find.byTooltip('Vissza'));
    await tester.pumpAndSettle();
    expect(controller.origin, oldOrigin);
    expect(controller.canOpenStation(moonDock.key), isFalse);
    final cinemaArchive = find.widgetWithText(OutlinedButton, 'Rambópanda');
    await tester.ensureVisible(cinemaArchive);
    await tester.pumpAndSettle();
    expect(tester.getRect(cinemaArchive).bottom, lessThanOrEqualTo(892));
    await tester.tap(cinemaArchive);
    await tester.pumpAndSettle();
    for (
      var attempt = 0;
      attempt < 300 && find.byType(RewardPage).evaluate().isEmpty;
      attempt++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.byType(RewardPage), findsOneWidget);
    expect(
      tester.widget<RewardPage>(find.byType(RewardPage)).asset,
      endsWith('/rambo_panda.png'),
    );
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
    await db.close();
  });
}
