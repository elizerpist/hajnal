import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide WaterTile;
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

import 'support/board_test_helpers.dart';

const _unwanted = [
  'fényszövőhöz most három lapka kell',
  'megérkeztél',
  'koppints a mozi vásznára',
  'elsőként a kilátót rakd le',
  'válaszd ki, melyik ágon folytatod',
  'elfogyott ez a lapka',
  'kérj egy lapkát a kezdéshez',
];

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await waitForWaterBoard(tester);
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void _silent(WidgetTester tester, WaterController controller, String phase) {
  expect(controller.message, isNull, reason: phase);
  expect(find.byType(SnackBar), findsNothing, reason: phase);
  final texts = tester
      .widgetList<Text>(find.byType(Text))
      .map((w) => w.data ?? w.textSpan?.toPlainText() ?? '')
      .join('\n')
      .toLowerCase();
  for (final forbidden in _unwanted) {
    expect(texts, isNot(contains(forbidden)), reason: '$phase widget text');
  }
  final labels = <String>[];
  final liveLabels = <String>[];
  void visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    labels.add(data.label.toLowerCase());
    if (data.flagsCollection.isLiveRegion) liveLabels.add(data.label);
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  final root = tester
      .binding
      .renderViews
      .single
      .owner!
      .semanticsOwner!
      .rootSemanticsNode!;
  visit(root);
  final allLabels = labels.join('\n');
  for (final forbidden in _unwanted) {
    expect(allLabels, isNot(contains(forbidden)), reason: '$phase semantics');
  }
  expect(
    liveLabels.where((s) => s != 'Pálya betöltése'),
    isEmpty,
    reason: '$phase has no success live region',
  );
}

Future<void> _tapBoardCell(WidgetTester tester, Cell cell) async {
  final board = find.byType(WaterBoardView);
  await tester.ensureVisible(board);
  await tester.pumpAndSettle();
  await waitForWaterBoard(tester);
  final camera = tester.widget<WaterBoardView>(board).frame!.camera;
  final point = camera.project(Offset(cell.column + .5, cell.row + .5));
  expect(
    camera.cellAt(point),
    cell,
    reason: 'fixture target $cell is visible and not under HUD',
  );
  await tester.tapAt(tester.getTopLeft(board) + point);
  await tester.pumpAndSettle();
}

void main() {
  for (final fullscreen in [false, true]) {
    testWidgets(
      'routine gameplay is silent in ${fullscreen ? 'fullscreen' : 'compact'}',
      (tester) async {
        rootBundle.evict(forestCatalogAsset);
        tester.view.physicalSize = const Size(412, 892);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final semantics = tester.ensureSemantics();
        final db = HajnalDatabase(NativeDatabase.memory());
        final root = StationFootprint(const Cell(2, 7), 1, key: 'lookout');
        final rootIndex = PathRules.rootCandidates(
          [],
          size: 1,
        ).indexOf(root.anchor);
        final castleIndex = PathRules.cinemaCandidates(
          [],
          milestone: vampireCastle,
          size: 1,
          stations: [root],
        ).indexOf(const Cell(6, 7));
        expect(rootIndex, greaterThanOrEqualTo(0));
        expect(castleIndex, greaterThanOrEqualTo(0));
        var choice = 0;
        final repo = WaterBoardRepository(
          db,
          choose: (count) {
            final index = choice++ == 0 ? rootIndex : castleIndex;
            expect(index, lessThan(count));
            return index;
          },
        );
        final controller = WaterController(repo);
        await tester.pumpWidget(
          MaterialApp(home: WaterPage(controller: controller)),
        );
        await waitForWaterBoard(tester);
        if (fullscreen) {
          await _tap(tester, find.byTooltip('Teljes képernyős térkép'));
        }
        _silent(tester, controller, 'empty');
        await _tap(
          tester,
          fullscreen
              ? find.byTooltip('Kilátó')
              : find.widgetWithText(OutlinedButton, 'Kilátó lerakása'),
        );
        await _tap(tester, find.widgetWithText(OutlinedButton, '1×1'));
        expect((await repo.load()).lookout?.anchor, const Cell(2, 7));
        _silent(tester, controller, 'first lookout');
        await _tap(
          tester,
          fullscreen
              ? find.byTooltip('Vámpírkastély')
              : find.widgetWithText(OutlinedButton, 'Vámpírkastély lerakása'),
        );
        await _tap(tester, find.widgetWithText(OutlinedButton, '1×1'));
        expect(
          (await repo.load()).stations['vampirkastely']?.anchor,
          const Cell(6, 7),
        );
        _silent(tester, controller, 'D=3 station');
        for (final x in [3, 4, 5]) {
          await _tap(
            tester,
            fullscreen
                ? find.byTooltip('+1 lapka')
                : find.widgetWithText(OutlinedButton, '+1 lapka'),
          );
          await _tapBoardCell(tester, Cell(x, 7));
          expect(controller.target, Cell(x, 7));
          await _tap(
            tester,
            find.text(fullscreen ? 'Lerakás' : 'Lerakom a lapkát'),
          );
          expect((await repo.load()).tiles.length, x - 2);
          _silent(tester, controller, x == 5 ? 'arrival' : 'road $x');
          if (x == 3) {
            expect(controller.state!.counts[TileType.straight], 0);
            await _tapBoardCell(tester, const Cell(4, 7));
            expect(controller.target, isNull);
            _silent(tester, controller, 'out of stock');
          }
        }
        expect((await repo.load()).stations['vampirkastely']!.reached, isTrue);
        expect(
          (await repo.load()).earnedRewards,
          vampireCastle.rewardKeys.toSet(),
        );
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
