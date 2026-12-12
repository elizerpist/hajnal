import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide WaterTile;
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/forest_choice.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

import 'support/board_test_helpers.dart';

Future<void> _fixture(HajnalDatabase db, WaterBoardRepository repo) async {
  await repo.load();
  await db.customStatement(
    '''INSERT INTO water_milestones (key,"column","row",size,reached)
       VALUES ('lookout',12,13,1,1)''',
  );
  for (final road in [
    const WaterTile(13, 13, TileType.tee, 0),
    const WaterTile(13, 14, TileType.curve, 1),
    const WaterTile(14, 14, TileType.tee, 0),
  ]) {
    final choice = ForestChoice.legacy(
      road.column,
      road.row,
      road.type,
      road.turns,
    );
    await db.customStatement(
      '''INSERT INTO water_tiles ("column","row",type,turns,variant_id,visual_seed,art_version)
         VALUES (?,?,?,?,?,?,?)''',
      [
        road.column,
        road.row,
        road.type.name,
        road.turns,
        choice.variantId,
        choice.seed,
        ForestChoice.artVersion,
      ],
    );
  }
  await repo.add(TileType.straight);
}

Future<void> _tapControl(WidgetTester tester, Finder target) async {
  expect(target, findsOneWidget);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _tapWorld(WidgetTester tester, Cell cell) async {
  final boardFinder = find.byKey(const Key('water-board'));
  await tester.ensureVisible(boardFinder);
  await tester.pumpAndSettle();
  final view = tester.widget<WaterBoardView>(find.byType(WaterBoardView));
  final camera = view.frame!.camera;
  final screen = camera.project(Offset(cell.column + .5, cell.row + .5));
  expect(camera.cellAt(screen), cell, reason: 'world cell must be tappable');
  await tester.tapAt(tester.getTopLeft(boardFinder) + screen);
  await tester.pumpAndSettle();
}

Future<void> _verifyMinimap(WidgetTester tester) async {
  final finder = find.byWidgetPredicate(
    (widget) =>
        widget is CustomPaint &&
        widget.painter.runtimeType.toString() == '_MapPainter',
  );
  expect(finder, findsOneWidget);
  final painter = tester.widget<CustomPaint>(finder).painter!;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  painter.paint(canvas, const Size(44, 44));
  final picture = recorder.endRecording();
  final bytes = (await tester.runAsync(() async {
    final image = await picture.toImage(44, 44);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    return data!.buffer.asUint8List();
  }))!;
  List<int> pixel(int x, int y) =>
      bytes.sublist((y * 44 + x) * 4, (y * 44 + x) * 4 + 4);
  final color = HajnalStyle.of(
    tester.element(finder),
  ).color('accent').toARGB32();
  final stationColor = [
    (color >> 16) & 255,
    (color >> 8) & 255,
    color & 255,
    (color >> 24) & 255,
  ];
  // The entire pixel interiors are inside (12,13) at a 44/16 scale.
  for (final (x, y) in [(33, 36), (34, 36), (33, 37), (34, 37)]) {
    expect(pixel(x, y), stationColor, reason: 'station color at ($x,$y)');
  }
  // At 44/14 the old station covered this rectangle. At least one of the
  // old interior pixels must be clear even when the viewport outline crosses.
  final oldInterior = [(38, 41), (39, 41), (38, 42), (39, 42)];
  expect(
    oldInterior.any(
      (p) => pixel(p.$1, p.$2).toString() != stationColor.toString(),
    ),
    isTrue,
    reason: 'the old 14-cell station position must not be filled',
  );
  picture.dispose();
}

void main() {
  for (final extended in [false, true]) {
    for (final perspective in [false, true]) {
      testWidgets(
        'real page edge interactions: extended=$extended 3D=$perspective',
        (tester) async {
          tester.view.physicalSize = const Size(412, 892);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final db = HajnalDatabase(NativeDatabase.memory());
          final repo = WaterBoardRepository(db);
          await tester.runAsync(() async {
            await _fixture(db, repo);
            await repo.setPerspective(perspective);
            await repo.setTileEngine(extended);
          });
          final controller = WaterController(repo);
          await tester.pumpWidget(
            MaterialApp(
              theme: hajnalTheme(),
              home: WaterPage(controller: controller),
            ),
          );
          await waitForWaterBoard(tester, complete: true);
          expect(controller.state!.extended, extended);
          expect(controller.state!.perspective, perspective);
          final before = controller.state!;

          controller.move(7, 7);
          await tester.pumpAndSettle();
          await _tapControl(tester, find.byTooltip('Nézet jobbra'));
          await _tapControl(tester, find.byTooltip('Nézet lefelé'));
          expect(controller.origin, const Cell(11, 11));
          expect(find.textContaining('16. oszlop'), findsOneWidget);
          expect(find.textContaining('16. sor'), findsOneWidget);
          await _verifyMinimap(tester);

          await _tapWorld(tester, const Cell(14, 14));
          expect(controller.placedSelection?.cell, const Cell(14, 14));
          await _tapWorld(tester, const Cell(14, 15));
          expect(controller.target, const Cell(14, 15));
          await _tapControl(tester, find.byTooltip('Nagyítás'));
          expect(controller.zoom, 1.5);
          await _tapWorld(tester, const Cell(15, 14));
          expect(controller.target, const Cell(15, 14));

          await _tapControl(tester, find.byTooltip('Teljes képernyős térkép'));
          expect(controller.zoom, 1.5);
          await _tapWorld(tester, const Cell(15, 14));
          expect(controller.target, const Cell(15, 14));
          await _verifyMinimap(tester);
          await _tapControl(tester, find.text('Lerakás'));
          await waitForWaterBoard(tester, complete: true);
          final reloaded = (await tester.runAsync(repo.load))!;
          final oldRoads = {
            for (final t in before.tiles)
              (t.column, t.row): (
                t.type,
                t.turns,
                t.variantId,
                t.visualSeed,
                t.artVersion,
              ),
          };
          final newRoads = {
            for (final t in reloaded.tiles)
              (t.column, t.row): (
                t.type,
                t.turns,
                t.variantId,
                t.visualSeed,
                t.artVersion,
              ),
          };
          expect(newRoads.keys.toSet(), {...oldRoads.keys, (15, 14)});
          for (final entry in oldRoads.entries) {
            expect(
              newRoads[entry.key],
              entry.value,
              reason: 'existing road is unchanged',
            );
          }
          expect(newRoads[(15, 14)]!.$1, TileType.straight);
          expect(reloaded.lookout!.anchor, before.lookout!.anchor);
          expect(reloaded.lookout!.size, before.lookout!.size);
          expect(reloaded.lookout!.reached, before.lookout!.reached);
          expect(reloaded.earnedRewards, before.earnedRewards);
          expect(reloaded.shownRewards, before.shownRewards);
          expect(reloaded.boardSeed, before.boardSeed);
          expect(reloaded.perspective, perspective);
          expect(reloaded.extended, extended);
          expect(
            reloaded.counts[TileType.straight],
            before.counts[TileType.straight]! - 1,
          );
          expect(
            controller.state!.tiles.any((t) => t.column == 15 && t.row == 14),
            isTrue,
          );

          await _tapControl(tester, find.byTooltip('Kompakt térkép'));
          expect(controller.origin, const Cell(11, 11));
          expect(controller.zoom, 1.5);
          await tester.pumpWidget(const SizedBox());
          await controller.close();
          controller.dispose();
          await db.close();
        },
      );
    }
  }
}
