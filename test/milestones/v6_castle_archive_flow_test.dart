import 'dart:ui' as ui;
import 'dart:math' as math;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide WaterTile;
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/reward_page.dart';
import 'package:hajnal/features/milestones/presentation/station_card.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

import 'support/board_test_helpers.dart';
import 'support/reward_test_helpers.dart';

Future<void> _waitForShown(
  WidgetTester tester,
  WaterBoardRepository repo,
  Set<String> expected,
) async {
  for (var i = 0; i < 120; i++) {
    await tester.pump(const Duration(milliseconds: 16));
    final actual = (await repo.load()).shownRewards;
    if (actual.length == expected.length && actual.containsAll(expected)) {
      return;
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
  }
  expect((await repo.load()).shownRewards, expected);
}

Future<(int, int)> _cardColors(
  WidgetTester tester,
  GlobalKey boundary,
  Finder card,
) async {
  final imageWidget = tester.widget<Image>(
    find.descendant(of: card, matching: find.byType(Image)),
  );
  await tester.runAsync(
    () => precacheImage(imageWidget.image, tester.element(card)),
  );
  await tester.pumpAndSettle();
  final box = tester.getRect(card).deflate(6);
  return (await tester.runAsync(() async {
    final render =
        boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await render.toImage();
    final rgba = (await image.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    ))!.buffer.asUint8List();
    var gray = 0;
    var colored = 0;
    for (var y = box.top.ceil(); y < box.bottom.floor(); y++) {
      for (var x = box.left.ceil(); x < box.right.floor(); x++) {
        final index = (y * image.width + x) * 4;
        final spread =
            math.max(rgba[index], math.max(rgba[index + 1], rgba[index + 2])) -
            math.min(rgba[index], math.min(rgba[index + 1], rgba[index + 2]));
        if (spread <= 3) gray++;
        if (spread >= 20) colored++;
      }
    }
    image.dispose();
    return (gray, colored);
  }))!;
}

void main() {
  testWidgets(
    'castle card and all archive photos follow actual persistent reward state',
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
        'INSERT INTO water_milestones (key, "column", "row", size, reached) VALUES (?, ?, ?, ?, ?)',
        ['lookout', 2, 7, 1, 1],
      );
      await db.customStatement(
        'INSERT INTO water_milestones (key, "column", "row", size, reached) VALUES (?, ?, ?, ?, ?)',
        ['vampirkastely', 6, 7, 1, 0],
      );
      for (var i = 0; i < 3; i++) {
        await repo.add(TileType.straight);
      }
      for (final x in [3, 4]) {
        await repo.place(x, 7, TileType.straight, 0);
      }
      final controller = WaterController(repo);
      final boundary = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(home: WaterPage(controller: controller)),
        ),
      );
      await waitForWaterBoard(tester, complete: true);
      final card = find.byKey(
        const ValueKey(('station-card', 'vampirkastely')),
      );
      StationCardArt cardArt() => tester.widget<StationCardArt>(card);
      expect(card, findsOneWidget);
      expect(cardArt().card.spec.active, isFalse);
      final lockedPixels = await _cardColors(tester, boundary, card);
      expect(lockedPixels.$1, greaterThan(200));
      expect(lockedPixels.$2, 0);
      expect((await repo.load()).earnedRewards, isEmpty);
      controller.select(const Cell(5, 7));
      await controller.confirm();
      await tester.pumpAndSettle();
      await waitForWaterBoard(tester, complete: true);
      expect(cardArt().card.spec.active, isTrue);
      final unlockedPixels = await _cardColors(tester, boundary, card);
      expect(unlockedPixels.$2, greaterThan(20));
      expect(
        (await repo.load()).earnedRewards,
        vampireCastle.rewardKeys.toSet(),
      );
      final seen = <String>{};
      for (final media in vampireCastle.media) {
        final target = find.byKey(
          ValueKey(('station-card-semantics', ('vampirkastely', media.key))),
        );
        expect(target, findsOneWidget);
        await tester.tapAt(tester.getCenter(target));
        await tester.pumpAndSettle();
        expect(
          tester.widget<RewardPage>(find.byType(RewardPage)).asset,
          media.asset,
        );
        expect(find.byType(PageView), findsNothing);
        await tester.drag(find.byType(RewardPage), const Offset(-200, 0));
        await tester.pumpAndSettle();
        expect(
          tester.widget<RewardPage>(find.byType(RewardPage)).asset,
          media.asset,
        );
        seen.add(media.key!);
        await _waitForShown(tester, repo, seen);
        expect((await repo.load()).shownRewards, seen);
        await tester.tap(find.byTooltip('Vissza'));
        await tester.pumpAndSettle();
      }
      final board = find.byType(WaterBoardView);
      await tester.ensureVisible(board);
      await tester.pumpAndSettle();
      final camera = tester.widget<WaterBoardView>(board).frame!.camera;
      final point = camera.project(const Offset(4.5, 7.5));
      await tester.tapAt(tester.getTopLeft(board) + point);
      await tester.pumpAndSettle();
      expect(controller.placedSelection?.cell, const Cell(4, 7));
      final delete = find.widgetWithText(FilledButton, 'Törlés');
      await tester.ensureVisible(delete);
      await tester.pumpAndSettle();
      await tester.tap(delete);
      await tester.pumpAndSettle();
      await waitForWaterBoard(tester, complete: true);
      expect(
        (await repo.load()).tiles.any(
          (tile) => tile.column == 4 && tile.row == 7,
        ),
        isFalse,
      );
      expect(cardArt().card.spec.active, isFalse);
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      final disconnectedPixels = await _cardColors(tester, boundary, card);
      expect(disconnectedPixels.$1, greaterThan(200));
      expect(disconnectedPixels.$2, 0);
      expect(
        (await repo.load()).earnedRewards,
        vampireCastle.rewardKeys.toSet(),
      );
      final oldCardCenter = tester.getCenter(card);
      await controller.toggleStationCards();
      await tester.pumpAndSettle();
      await waitForWaterBoard(tester, complete: true);
      expect(card, findsNothing);
      await tester.tapAt(oldCardCenter);
      await tester.pumpAndSettle();
      expect(find.byType(RewardPage), findsNothing);

      for (final media in vampireCastle.media) {
        final entry = find.widgetWithText(OutlinedButton, media.label);
        await tester.ensureVisible(entry);
        await tester.pumpAndSettle();
        await tester.tap(entry);
        await tester.pumpAndSettle();
        expect(find.byType(RewardPage), findsOneWidget);
        expect(
          tester.widget<RewardPage>(find.byType(RewardPage)).asset,
          media.asset,
        );
        await waitForRewardImage(tester);
        final photos = tester.widgetList<Image>(
          find.descendant(
            of: find.byType(RewardPage),
            matching: find.byType(Image),
          ),
        );
        expect(
          photos.any((image) {
            final provider = image.image;
            final asset = provider is ResizeImage
                ? provider.imageProvider
                : provider;
            return asset is AssetImage && asset.assetName == media.asset;
          }),
          isTrue,
        );
        seen.add(media.key!);
        await _waitForShown(tester, repo, seen);
        expect((await repo.load()).shownRewards, seen);
        await tester.tap(find.byTooltip('Vissza'));
        await tester.pumpAndSettle();
      }
      await controller.toggleStationCards();
      controller.select(const Cell(4, 7));
      await controller.confirm();
      await tester.pumpAndSettle();
      await waitForWaterBoard(tester, complete: true);
      expect(cardArt().card.spec.active, isTrue);
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getCenter(card));
      await tester.pumpAndSettle();
      expect(find.byType(RewardPage), findsOneWidget);
      expect(
        tester.widget<RewardPage>(find.byType(RewardPage)).asset,
        vampireCastle.media.first.asset,
      );
      expect((await repo.load()).shownRewards, seen);
      await tester.tap(find.byTooltip('Vissza'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      await controller.close();
      controller.dispose();
      await db.close();
    },
  );

  for (final station in [airshipHarbor, stormGardener]) {
    testWidgets('${station.label} opens each separate map photo', (
      tester,
    ) async {
      rootBundle.evict(forestCatalogAsset);
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = HajnalDatabase(NativeDatabase.memory());
      final repo = WaterBoardRepository(db);
      await repo.load();
      await db.customStatement(
        'INSERT INTO water_milestones (key, "column", "row", size, reached) VALUES (?, 2, 7, 1, 1), (?, 6, 7, 1, 1)',
        ['lookout', station.key],
      );
      await db.customStatement(
        "INSERT INTO water_tiles (\"column\", \"row\", type, turns, variant_id, visual_seed, art_version) VALUES (3, 7, 'straight', 0, 'straight_meadow', 71, 1), (4, 7, 'straight', 0, 'straight_meadow', 72, 1), (5, 7, 'straight', 0, 'straight_meadow', 73, 1)",
      );
      for (final media in station.media) {
        await db.customStatement(
          'INSERT INTO water_rewards (key, shown) VALUES (?, 0)',
          [media.key],
        );
      }
      final controller = WaterController(repo);
      await tester.pumpWidget(
        MaterialApp(home: WaterPage(controller: controller)),
      );
      await waitForWaterBoard(tester, complete: true);
      final seen = <String>{};
      for (final media in station.media) {
        final target = find.byKey(
          ValueKey(('station-card-semantics', (station.key, media.key))),
        );
        expect(target, findsOneWidget);
        await tester.tapAt(tester.getCenter(target));
        await tester.pumpAndSettle();
        expect(
          tester.widget<RewardPage>(find.byType(RewardPage)).asset,
          media.asset,
        );
        expect(find.byType(PageView), findsNothing);
        seen.add(media.key!);
        await _waitForShown(tester, repo, seen);
        await tester.tap(find.byTooltip('Vissza'));
        await tester.pumpAndSettle();
      }
      await tester.pumpWidget(const SizedBox());
      await controller.close();
      controller.dispose();
      await db.close();
    });
  }
}
