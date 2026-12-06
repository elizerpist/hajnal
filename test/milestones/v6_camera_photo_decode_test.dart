import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide WaterTile;
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

import 'support/board_test_helpers.dart';

class _CodecCountingBinding extends AutomatedTestWidgetsFlutterBinding {
  int codecCalls = 0;
  @override
  Future<ui.Codec> instantiateImageCodecWithSize(
    ui.ImmutableBuffer buffer, {
    ui.TargetImageSizeCallback? getTargetSize,
  }) {
    codecCalls++;
    return super.instantiateImageCodecWithSize(
      buffer,
      getTargetSize: getTargetSize,
    );
  }
}

void main() {
  final binding = _CodecCountingBinding();
  testWidgets(
    '60 fullscreen camera moves and zoom keep real decoded photo thumbnail in cache',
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
        ['lookout', 4, 6, 1, 1],
      );
      await db.customStatement(
        'INSERT INTO water_milestones (key, "column", "row", size, reached) VALUES (?, ?, ?, ?, ?)',
        ['garden_cinema', 8, 6, 1, 0],
      );
      for (final x in [5, 6, 7]) {
        await repo.add(TileType.straight);
        expect(
          await repo.place(x, 6, TileType.straight, 0),
          PlaceResult.placed,
        );
      }
      expect((await repo.load()).stations['garden_cinema']!.reached, isTrue);
      await repo.setPerspective(true);
      await repo.setTileEngine(true);
      final controller = WaterController(repo);
      await tester.pumpWidget(
        MaterialApp(home: WaterPage(controller: controller)),
      );
      await waitForWaterBoard(tester);
      await tester.tap(find.byTooltip('Teljes képernyős térkép'));
      await tester.pumpAndSettle();
      for (var i = 0; i < 100; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
        if (find.byKey(const Key('water-board-loading')).evaluate().isEmpty &&
            find
                .byKey(const ValueKey(('station-card', 'garden_cinema')))
                .evaluate()
                .isNotEmpty) {
          break;
        }
      }
      expect(find.byKey(const Key('water-board-loading')), findsNothing);
      final card = find.byKey(
        const ValueKey(('station-card', 'garden_cinema')),
      );
      expect(card, findsOneWidget);
      final photo = tester.widget<Image>(
        find.descendant(of: card, matching: find.byType(Image)),
      );
      final provider = photo.image;
      expect(provider, isA<ResizeImage>());
      final asset = (provider as ResizeImage).imageProvider;
      expect(asset, isA<AssetImage>());
      expect(
        (asset as AssetImage).assetName,
        endsWith('/rambo_panda_card.png'),
      );
      await tester.runAsync(
        () => precacheImage(provider, tester.element(card)),
      );
      await tester.pumpAndSettle();
      final configuration = createLocalImageConfiguration(tester.element(card));
      final warmStatus = await provider.obtainCacheStatus(
        configuration: configuration,
      );
      expect(
        warmStatus?.live,
        isTrue,
        reason: 'real photo thumbnail is decoded and live',
      );
      final baseline = binding.codecCalls;
      expect(
        baseline,
        greaterThan(0),
        reason: 'initial board really invoked the Flutter image codec hook',
      );
      final start = controller.origin;
      for (var i = 0; i < 60; i++) {
        final right = i.isEven;
        await tester.tap(
          find.byTooltip(right ? 'Nézet jobbra' : 'Nézet balra'),
        );
        await tester.pump();
        expect(
          controller.origin.column,
          start.column + (right ? 1 : 0),
          reason: 'every valid camera event is applied',
        );
        if (i == 14 || i == 29) {
          await tester.tap(find.byTooltip('Nagyítás'));
          await tester.pump();
        } else if (i == 44 || i == 59) {
          await tester.tap(find.byTooltip('Kicsinyítés'));
          await tester.pump();
        }
      }
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(controller.origin, start);
      expect(controller.zoom, 1);
      final board = tester.widget<WaterBoardView>(find.byType(WaterBoardView));
      expect(
        board.frame!.camera.worldFocus,
        Offset(start.column + 3.5, start.row + 3.5),
      );
      expect(
        binding.codecCalls - baseline,
        0,
        reason:
            'no Flutter image codec loads during 60 camera taps and four zoom changes',
      );
      // Positive control: evict and reload the exact photo thumbnail, proving the
      // hook observes a genuine codec request rather than just a custom metric.
      expect(await provider.evict(configuration: configuration), isTrue);
      final beforeReload = binding.codecCalls;
      await tester.runAsync(
        () => precacheImage(provider, tester.element(card)),
      );
      await tester.pumpAndSettle();
      expect(
        binding.codecCalls,
        greaterThan(beforeReload),
        reason: 'evicted actual thumbnail must invoke the codec hook',
      );
      await tester.pumpWidget(const SizedBox());
      await controller.close();
      controller.dispose();
      await db.close();
    },
  );
}
