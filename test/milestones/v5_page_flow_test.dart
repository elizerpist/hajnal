import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide WaterTile;
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/reward_page.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

import 'support/board_test_helpers.dart';
import 'support/reward_test_helpers.dart';

class _FourStationStore implements MultiStationWaterBoardStore {
  final shown = <String>{};

  @override
  Future<WaterState> load() async => WaterState(
    {},
    [
      for (final x in [1, 2, 3, 5, 6, 7, 9, 10, 11])
        WaterTile(x, 0, TileType.straight, 0),
    ],
    stations: const {
      'lookout': StationState('lookout', Cell(0, 0), 1, true),
      'garden_cinema': StationState('garden_cinema', Cell(4, 0), 1, true),
      'holdsteg': StationState('holdsteg', Cell(8, 0), 1, true),
      'fenyszovo': StationState('fenyszovo', Cell(12, 0), 1, true),
    },
    earnedRewards: const {
      'rambo_panda',
      'holdsteg_nagy_fogas',
      'fenyszovo_aurora',
    },
    shownRewards: shown,
  );

  @override
  Future<void> markNamedRewardShown(String? key) async {
    if (key != null) shown.add(key);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> capturePage(
  WidgetTester tester,
  GlobalKey key,
  String name,
) async {
  if (!const bool.fromEnvironment('V5_CAPTURE')) return;
  await tester.runAsync(() async {
    final image =
        await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary)
            .toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final directory = Directory('evidence/v5-page');
    await directory.create(recursive: true);
    await File(
      '${directory.path}/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  testWidgets('all four connected station cards open their own photo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    svg.cache.clear();
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.runAsync(() async {
      final context = tester.element(find.byType(SizedBox).first);
      await prepareForestAssets(context, await ForestCatalog.load());
      for (final name in [
        'kilato_hajnal',
        'rambo_panda',
        'holdsteg_nagy_fogas',
        'fenyszovo_aurora',
      ]) {
        await precacheImage(
          AssetImage('assets/artwork/milestones/rewards/$name.png'),
          context,
        );
      }
    });
    final store = _FourStationStore();
    final controller = WaterController(store);
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: WaterPage(controller: controller),
      ),
    );
    await tester.pumpAndSettle();
    await waitForWaterBoard(tester, complete: true);
    await tester.tap(find.byTooltip('Teljes képernyős térkép'));
    await tester.pumpAndSettle();
    await waitForWaterBoard(tester, complete: true);
    expect(find.byTooltip('Kompakt térkép'), findsOneWidget);
    for (final entry in [
      ('lookout', 0, 'kilato_hajnal'),
      ('garden_cinema', 4, 'rambo_panda'),
      ('holdsteg', 8, 'holdsteg_nagy_fogas'),
      ('fenyszovo', 12, 'fenyszovo_aurora'),
    ]) {
      final wantedColumn = (entry.$2 - 3).clamp(-3, 10);
      controller.move(
        wantedColumn - controller.origin.column,
        -3 - controller.origin.row,
      );
      await tester.pumpAndSettle();
      final card = find.byKey(ValueKey(('station-card-semantics', entry.$1)));
      expect(card, findsOneWidget, reason: entry.$1);
      await tester.tapAt(tester.getCenter(card));
      await tester.pumpAndSettle();
      expect(find.byType(RewardPage), findsOneWidget, reason: entry.$1);
      expect(
        tester.widget<RewardPage>(find.byType(RewardPage)).asset,
        'assets/artwork/milestones/rewards/${entry.$3}.png',
      );
      await waitForRewardImage(tester);
      await tester.tap(find.byTooltip('Vissza'));
      await tester.pump();
      if (entry.$1 == 'lookout') {
        final board = tester.widget<WaterBoardView>(
          find.byType(WaterBoardView),
        );
        final camera = board.frame!.camera;
        final position =
            tester.getTopLeft(find.byKey(const Key('water-board'))) +
            camera.project(const Offset(2.5, .5));
        await tester.tapAt(position);
        await tester.pump();
        expect(
          controller.placedSelection?.cell,
          const Cell(2, 0),
          reason:
              'the first map tap after closing the image must reach the board',
        );
      }
      await tester.pumpAndSettle();
      expect(find.byTooltip('Kompakt térkép'), findsOneWidget);
    }
    expect(store.shown, {
      'rambo_panda',
      'holdsteg_nagy_fogas',
      'fenyszovo_aurora',
    });
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });

  testWidgets('empty board, first station, fullscreen and card preference', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    if (const bool.fromEnvironment('V5_CAPTURE')) {
      await tester.runAsync(() async {
        await (FontLoader(
          'Roboto',
        )..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf'))).load();
        await (FontLoader(
          'MaterialIcons',
        )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
      });
    }
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.runAsync(
      () async => prepareForestAssets(
        tester.element(find.byType(SizedBox).first),
        await ForestCatalog.load(),
      ),
    );
    final db = HajnalDatabase(NativeDatabase.memory());
    final store = WaterBoardRepository(db, choose: (count) => count ~/ 2);
    final controller = WaterController(store);
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: RepaintBoundary(
          key: key,
          child: WaterPage(controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await waitForWaterBoard(tester);
    if (const bool.fromEnvironment('V5_CAPTURE')) {
      for (
        var i = 0;
        i < 200 &&
            find.byKey(const Key('water-world-complete')).evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump();
      }
      expect(find.byKey(const Key('water-board')), findsOneWidget);
    }
    expect(controller.state!.stations, isEmpty);
    await capturePage(tester, key, 'empty-compact');
    expect(find.text('Elsőként a Kilátót rakd le.'), findsNothing);
    final lookout = find.text('Kilátó lerakása');
    await tester.ensureVisible(lookout);
    await tester.tap(lookout);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('2×2'));
    await tester.tap(find.text('2×2'));
    await tester.pumpAndSettle();
    expect(controller.state!.lookout?.size, 2);
    for (
      var i = 0;
      i < 200 &&
          find.byKey(const Key('water-world-complete')).evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
    }
    expect(find.byKey(const Key('water-board')), findsOneWidget);
    expect(find.byKey(const Key('water-world-complete')), findsOneWidget);
    await tester.ensureVisible(find.text('Víztábla  16 × 16'));
    await tester.pumpAndSettle();
    if (const bool.fromEnvironment('V5_CAPTURE')) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(seconds: 2)),
      );
      await tester.pumpAndSettle();
    }
    await capturePage(tester, key, 'lookout-compact');
    final placed = controller.state!.lookout!.anchor;
    await tester.ensureVisible(find.byTooltip('Teljes képernyős térkép'));
    await tester.tap(find.byTooltip('Teljes képernyős térkép'));
    await tester.pump();
    await waitForWaterBoard(tester, complete: true);
    expect(find.byKey(const Key('water-board')), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Kompakt térkép'), findsOneWidget);
    if (const bool.fromEnvironment('V5_CAPTURE')) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(seconds: 2)),
      );
      await tester.pumpAndSettle();
    }
    await capturePage(tester, key, 'lookout-fullscreen');
    await tester.tap(find.byTooltip('Képkártyák elrejtése'));
    await tester.pumpAndSettle();
    await waitForWaterBoard(tester, complete: true);
    expect(controller.state!.showStationCards, isFalse);
    expect((await store.load()).showStationCards, isFalse);
    expect(controller.state!.lookout!.anchor, placed);
    final initialFocus = controller.origin;
    controller.move(7, 7);
    await tester.pump();
    final focus = controller.origin;
    await tester.tap(find.byTooltip('Kompakt térkép'));
    await tester.pump();
    await waitForWaterBoard(tester, complete: true);
    expect(find.byKey(const Key('water-board')), findsOneWidget);
    await tester.pumpAndSettle();
    expect(controller.origin, focus);
    expect(find.byTooltip('Teljes képernyős térkép'), findsOneWidget);
    await tester.tap(find.byTooltip('Teljes képernyős térkép'));
    await tester.pump();
    await waitForWaterBoard(tester, complete: true);
    expect(find.byKey(const Key('water-board')), findsOneWidget);
    await tester.pumpAndSettle();
    expect(controller.origin, focus);
    await tester.tap(find.byTooltip('Fényszövő'));
    await tester.pumpAndSettle();
    expect(find.text('2×2'), findsOneWidget);
    await capturePage(tester, key, 'fenyszovo-size-fullscreen');
    await tester.tap(find.byTooltip('Kompakt térkép'));
    await tester.pumpAndSettle();
    expect(controller.origin, focus);
    expect(find.text('2×2'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('Teljes képernyős térkép'));
    await tester.tap(find.byTooltip('Teljes képernyős térkép'));
    await tester.pumpAndSettle();
    await waitForWaterBoard(tester, complete: true);
    controller.selectPlaced(placed);
    await tester.pump();
    expect(find.text('Törlés'), findsOneWidget);
    expect(find.text('2×2'), findsNothing);
    await capturePage(tester, key, 'selected-fullscreen');
    await tester.tap(find.text('Bezárás'));
    await tester.pump();
    expect(find.text('Törlés'), findsNothing);
    controller.move(
      initialFocus.column - controller.origin.column,
      initialFocus.row - controller.origin.row,
    );
    await tester.pump();
    await tester.tap(find.byTooltip('2D, váltás 3D-re'));
    await tester.pumpAndSettle();
    await capturePage(tester, key, 'lookout-3d-fullscreen');
    await controller.add();
    await tester.pumpAndSettle();
    expect(find.text('Lerakás'), findsNothing);
    await waitForWaterBoard(tester, complete: true);
    final target = controller.target!;
    final board = tester.widget<WaterBoardView>(find.byType(WaterBoardView));
    final point = board.frame!.camera.project(
      Offset(target.column + .5, target.row + .5),
    );
    await tester.tapAt(point);
    await tester.pump();
    await waitForWaterBoard(tester, complete: true);
    expect(find.text('Lerakás'), findsOneWidget);
    await tester.tap(find.byTooltip('Fényszövő'));
    await tester.pump();
    expect(find.text('2×2'), findsOneWidget);
    // The picker and right toolbar can cover the projected target. Verify that
    // HUD hits are rejected, then use the visible camera controls to expose it.
    await tester.tap(find.byTooltip('Nézet felfelé'));
    await tester.pump();
    expect(find.text('2×2'), findsOneWidget);
    final liveBoard = find.byType(WaterBoardView);
    final blockedCamera = tester
        .widget<WaterBoardView>(liveBoard)
        .frame!
        .camera;
    final worldPoint = Offset(target.column + .5, target.row + .5);
    final blockedPoint = blockedCamera.project(worldPoint);
    expect(blockedCamera.viewport.contains(blockedPoint), isTrue);
    expect(
      blockedCamera.occlusions.any((hud) => hud.contains(blockedPoint)),
      isTrue,
    );
    expect(blockedCamera.cellAt(blockedPoint), isNull);
    await tester.tap(find.byTooltip('Nézet jobbra'));
    await tester.pump();
    final liveCamera = tester.widget<WaterBoardView>(liveBoard).frame!.camera;
    final livePoint = liveCamera.project(worldPoint);
    expect(liveCamera.cellAt(livePoint), target);
    await tester.tapAt(tester.getTopLeft(liveBoard) + livePoint);
    await tester.pump();
    await waitForWaterBoard(tester, complete: true);
    expect(find.text('2×2'), findsNothing);
    expect(find.text('Lerakás'), findsOneWidget);
    await tester.tap(find.text('Lerakás'));
    await tester.pumpAndSettle();
    expect(find.text('Lerakás'), findsNothing);
    await waitForWaterBoard(tester, complete: true);
    final roadLabel =
        '${target.row + 1}. sor, ${target.column + 1}. oszlop, foglalt';
    tester.semantics.tap(find.semantics.byLabel(roadLabel));
    await tester.pump();
    await waitForWaterBoard(tester, complete: true);
    expect(find.text('Törlés'), findsOneWidget);
    tester.semantics.tap(find.semantics.byLabel('Törlés'));
    await tester.pumpAndSettle();
    expect(controller.state!.tiles, isEmpty);
    expect(controller.state!.showStationCards, isFalse);
    expect(tester.takeException(), isNull);
    semantics.dispose();
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
    await db.close();
  });
}
