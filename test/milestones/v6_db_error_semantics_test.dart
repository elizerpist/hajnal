import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide WaterTile;
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

import 'support/board_test_helpers.dart';

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await waitForWaterBoard(tester);
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void _expectAnnouncedError(WidgetTester tester, String message) {
  final error = find.text(message);
  expect(error, findsOneWidget);
  expect(find.bySemanticsLabel(message), findsOneWidget);
  expect(
    find.ancestor(
      of: error,
      matching: find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.liveRegion == true,
      ),
    ),
    findsWidgets,
  );
}

void main() {
  for (final fullscreen in [false, true]) {
    testWidgets(
      'real database errors and stale revision are accessible: fullscreen=$fullscreen',
      (tester) async {
        rootBundle.evict(forestCatalogAsset);
        tester.view.physicalSize = const Size(412, 892);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final semantics = tester.ensureSemantics();
        final db = HajnalDatabase(NativeDatabase.memory());
        final rootIndex = PathRules.rootCandidates(
          [],
          size: 1,
        ).indexOf(const Cell(2, 7));
        expect(rootIndex, greaterThanOrEqualTo(0));
        final repo = WaterBoardRepository(db, choose: (_) => rootIndex);
        final controller = WaterController(repo);
        await tester.pumpWidget(
          MaterialApp(
            theme: hajnalTheme(),
            home: WaterPage(controller: controller),
          ),
        );
        await waitForWaterBoard(tester);
        if (fullscreen) {
          await _tap(tester, find.byTooltip('Teljes képernyős térkép'));
          await waitForWaterBoard(tester);
        }
        await _tap(
          tester,
          fullscreen
              ? find.byTooltip('Kilátó')
              : find.widgetWithText(OutlinedButton, 'Kilátó lerakása'),
        );
        await _tap(tester, find.widgetWithText(OutlinedButton, '1×1'));
        expect((await repo.load()).lookout?.anchor, const Cell(2, 7));

        // Reject the actual SQLite INSERT, while leaving subsequent reads intact.
        await db.customStatement(
          "CREATE TRIGGER reject_test_inventory BEFORE INSERT ON water_inventory BEGIN SELECT RAISE(ABORT, 'test write failure'); END",
        );
        final add = fullscreen
            ? find.byTooltip('+1 lapka')
            : find.widgetWithText(OutlinedButton, '+1 lapka');
        await _tap(tester, add);
        _expectAnnouncedError(tester, 'Nem sikerült menteni. Próbáld újra.');
        expect((await repo.load()).counts[TileType.straight], 0);
        await db.customStatement('DROP TRIGGER reject_test_inventory');
        await _tap(tester, add);
        expect((await repo.load()).counts[TileType.straight], 1);

        final cell = controller.targets.keys.first;
        final board = find.byType(WaterBoardView);
        await tester.ensureVisible(board);
        await tester.pumpAndSettle();
        final camera = tester.widget<WaterBoardView>(board).frame!.camera;
        await tester.tapAt(
          tester.getTopLeft(board) +
              camera.project(Offset(cell.column + .5, cell.row + .5)),
        );
        await tester.pumpAndSettle();
        expect(controller.target, cell);
        final priorRevision = controller.state!.revision;
        await db.customStatement(
          'UPDATE water_game SET revision = revision + 1 WHERE id = 1',
        );
        expect((await repo.load()).revision, priorRevision + 1);
        expect(controller.state!.revision, priorRevision);
        await _tap(
          tester,
          find.text(fullscreen ? 'Lerakás' : 'Lerakom a lapkát'),
        );
        _expectAnnouncedError(
          tester,
          'A kiválasztott útvég megváltozott. Válassz újra.',
        );
        final state = await repo.load();
        expect(state.tiles, isEmpty);
        expect(state.counts[TileType.straight], 1);
        expect(controller.state!.revision, priorRevision + 1);

        await _tap(
          tester,
          fullscreen
              ? find.byTooltip('Pálya visszaállítása')
              : find.text('Reset'),
        );
        expect(find.text('Visszaállítod a pályát?'), findsOneWidget);
        final confirm = find.widgetWithText(
          FilledButton,
          'Pálya visszaállítása',
        );
        expect(confirm, findsOneWidget);
        final node = tester.getSemantics(confirm);
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
        expect(node.label, contains('Pálya visszaállítása'));
        await _tap(tester, find.text('Mégse'));
        expect((await repo.load()).lookout, isNotNull);
        await waitForWaterBoard(tester, complete: true);
        await tester.pumpWidget(const SizedBox());
        await controller.close();
        controller.dispose();
        await db.close();
        semantics.dispose();
      },
    );
  }
}
