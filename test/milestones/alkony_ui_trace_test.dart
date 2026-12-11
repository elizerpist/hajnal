import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide WaterTile;
import 'package:hajnal/features/milestones/application/board_diagnostics.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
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

void main() {
  testWidgets(
    'real station and road taps reach matching actual draw and stay silent at idle',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = HajnalDatabase(NativeDatabase.memory());
      final root = StationFootprint(const Cell(4, 6), 1, key: 'lookout');
      final rootIndex = PathRules.rootCandidates(
        [],
        size: 1,
      ).indexOf(root.anchor);
      final stationIndex = PathRules.cinemaCandidates(
        [],
        milestone: vampireCastle,
        size: 1,
        stations: [root],
      ).indexOf(const Cell(8, 6));
      expect(rootIndex, greaterThanOrEqualTo(0));
      expect(stationIndex, greaterThanOrEqualTo(0));
      var selection = 0;
      final repo = WaterBoardRepository(
        db,
        choose: (_) => selection++ == 0 ? rootIndex : stationIndex,
      );
      await repo.load();
      await db.customStatement(
        "UPDATE water_game SET tile_engine='extended', perspective=1 WHERE id=1",
      );
      final log = BoardDiagnostics()
        ..startPlacementTrace({'appSha': 'trace-test'});
      final controller = WaterController(repo, diagnostics: log);
      await tester.pumpWidget(
        MaterialApp(
          home: WaterPage(controller: controller, diagnostics: log),
        ),
      );
      await waitForWaterBoard(tester, complete: true);
      await _tap(tester, find.byTooltip('Teljes képernyős térkép'));
      await waitForWaterBoard(tester, complete: true);
      await _tap(tester, find.byTooltip('Kilátó'));
      await _tap(tester, find.widgetWithText(OutlinedButton, '1×1'));
      await waitForWaterBoard(tester, complete: true);
      Future<void> waitForLine(String text) async {
        final clock = Stopwatch()..start();
        while (!log.operationLines.any((line) => line.contains(text)) &&
            clock.elapsed < const Duration(seconds: 20)) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump();
        }
        expect(
          log.operationLines,
          contains(predicate<String>((line) => line.contains(text))),
          reason: log.shortReport,
        );
      }

      await waitForLine('rajz beadva');
      expect(log.operationLines.single, contains('típus=lookout'));
      expect(log.operationLines.single, contains('rev='));
      expect(
        log.operationLines.single,
        isNot(contains('transaction_begin→transaction_end=?')),
      );
      await _tap(tester, find.byTooltip('+1 lapka'));
      await waitForWaterBoard(tester, complete: true);
      final board = find.byType(WaterBoardView);
      final camera = tester.widget<WaterBoardView>(board).frame!.camera;
      final target = const Cell(5, 6);
      final point = camera.project(const Offset(5.5, 6.5));
      expect(camera.cellAt(point), target);
      await tester.tapAt(tester.getTopLeft(board) + point);
      await tester.pumpAndSettle();
      await waitForWaterBoard(tester, complete: true);
      expect(controller.target, target);
      await _tap(tester, find.text('Lerakás'));
      final clock = Stopwatch()..start();
      while (log.operationLines.length < 2 &&
          clock.elapsed < const Duration(seconds: 20)) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump();
      }
      final drawClock = Stopwatch()..start();
      while ((log.operationLines.length < 2 ||
              !log.operationLines.last.contains('rajz beadva')) &&
          drawClock.elapsed < const Duration(seconds: 20)) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump();
      }
      await waitForLine('típus=straight');
      expect(
        log.operationLines.last,
        contains('rajz beadva'),
        reason: log.shortReport,
      );
      expect(
        log.operationLines.last,
        contains('asset=assets/artwork/milestones/forest/tiles/'),
      );
      final snapshot = log.shortReport;
      stdout.writeln('ALKONY_UI_TRACE\n$snapshot');
      await tester.pump(const Duration(seconds: 1));
      expect(log.shortReport, snapshot);
      expect((await repo.load()).tiles, hasLength(1));
      await tester.pumpWidget(const SizedBox());
      await controller.close();
      controller.dispose();
      await db.close();
    },
  );
}
