import 'historical_board_fixture.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';

Future<void> _prepareForest(WidgetTester tester) async {
  BuildContext? context;
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (value) {
          context = value;
          return const SizedBox();
        },
      ),
    ),
  );
  await tester.runAsync(() async {
    final catalog = await ForestCatalog.load();
    await prepareForestAssets(context!, catalog);
  });
}

Future<void> _waitForBoard(WidgetTester tester) async {
  for (
    var attempt = 0;
    attempt < 1500 &&
        find.byKey(const Key('water-world-complete')).evaluate().isEmpty;
    attempt++
  ) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(find.byKey(const Key('water-world-complete')), findsOneWidget);
  expect(find.byKey(const Key('water-board-loading')), findsNothing);
  expect(find.byKey(const Key('water-board')), findsOneWidget);
}

void main() {
  testWidgets('earned reward opens, survives reset and opens again', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await _prepareForest(tester);
    final db = HajnalDatabase(NativeDatabase.memory());
    await installHistoricalRoot(db);
    final index = PathRules.cinemaCandidates(
      [],
      stations: [historicalRoot],
    ).indexOf(const Cell(8, 6));
    final store = WaterBoardRepository(db, choose: (_) => index);
    await store.deploy(null);
    for (final x in [5, 6]) {
      await store.add(TileType.straight);
      await store.place(x, 6, TileType.straight, 0);
    }
    await store.add(TileType.straight);
    final controller = WaterController(store);
    await tester.pumpWidget(
      MaterialApp(home: WaterPage(controller: controller)),
    );
    await tester.pumpAndSettle();
    await _waitForBoard(tester);
    controller.move(1, 0);
    await tester.pump();
    controller.select(const Cell(7, 6));
    await tester.pump();
    expect((await store.load()).rewardEarned, isFalse);
    await controller.confirm();
    await tester.pumpAndSettle();
    await _waitForBoard(tester);
    expect(find.byTooltip('Vissza'), findsNothing);
    expect((await store.load()).rewardShown, isFalse);
    await tester.tap(find.bySemanticsLabel('Kertmozi, Rambópanda megnyitása'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(seconds: 2));
    });
    await tester.pumpAndSettle();
    expect(find.byTooltip('Vissza'), findsOneWidget);
    expect((await store.load()).rewardShown, isTrue);
    await tester.tap(find.byTooltip('Vissza'));
    await tester.pumpAndSettle();
    expect(controller.origin, const Cell(4, 3));
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pálya visszaállítása'));
    await tester.pumpAndSettle();
    final after = await store.load();
    expect(after.cinema, isNull);
    expect(after.tiles, isEmpty);
    expect(after.rewardEarned, isTrue);
    await tester.ensureVisible(find.text('Rambópanda'));
    await tester.tap(find.text('Rambópanda'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Vissza'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
    await db.close();
  });
  testWidgets('a pending reward waits for an explicit screen tap', (
    tester,
  ) async {
    await _prepareForest(tester);
    final db = HajnalDatabase(NativeDatabase.memory());
    await installHistoricalRoot(db);
    final index = PathRules.cinemaCandidates(
      [],
      stations: [historicalRoot],
    ).indexOf(const Cell(8, 6));
    final store = WaterBoardRepository(db, choose: (_) => index);
    await store.deploy(null);
    for (final x in [5, 6, 7]) {
      await store.add(TileType.straight);
      await store.place(x, 6, TileType.straight, 0);
    }
    expect((await store.load()).rewardShown, isFalse);
    final controller = WaterController(store);
    await tester.pumpWidget(
      MaterialApp(home: WaterPage(controller: controller)),
    );
    await tester.pumpAndSettle();
    await _waitForBoard(tester);
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(seconds: 2));
    });
    await tester.pumpAndSettle();
    expect(find.byTooltip('Vissza'), findsNothing);
    expect((await store.load()).rewardShown, isFalse);
    await tester.tap(find.bySemanticsLabel('Kertmozi, Rambópanda megnyitása'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(seconds: 2));
    });
    await tester.pumpAndSettle();
    expect(find.byTooltip('Vissza'), findsOneWidget);
    expect((await store.load()).rewardShown, isTrue);
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
    await db.close();
  });
}
