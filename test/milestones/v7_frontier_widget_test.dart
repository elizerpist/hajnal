import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

import 'support/board_test_helpers.dart';
import 'v7_frontier_test.dart' show FrontierStore;

class _WidgetStore extends FrontierStore {
  _WidgetStore(this.perspective);
  final bool perspective;

  @override
  Future<WaterState> load() async => WaterState(
    counts,
    roads,
    stations: stations,
    revision: revision,
    perspective: perspective,
  );
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  expect(finder.hitTestable(), findsOneWidget);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  for (final fullscreen in [false, true]) {
    for (final perspective in [false, true]) {
      testWidgets(
        'D3 castle leaves physical plus tappable, fullscreen=$fullscreen 3D=$perspective',
        (tester) async {
          rootBundle.evict(forestCatalogAsset);
          tester.view.physicalSize = const Size(412, 892);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final semantics = tester.ensureSemantics();
          final store = _WidgetStore(perspective);
          final controller = WaterController(store);
          await tester.pumpWidget(
            MaterialApp(
              theme: hajnalTheme(),
              home: WaterPage(controller: controller),
            ),
          );
          await waitForWaterBoard(tester);
          if (fullscreen) {
            await _tap(tester, find.byTooltip('Teljes képernyős térkép'));
          }
          final castleButton = fullscreen
              ? find.byTooltip('Vámpírkastély')
              : find.widgetWithText(OutlinedButton, 'Vámpírkastély lerakása');
          await _tap(tester, castleButton);
          await _tap(tester, find.widgetWithText(OutlinedButton, '3×3'));
          expect(
            controller.state!.stations['vampirkastely']?.anchor,
            const Cell(2, 9),
          );
          await waitForWaterBoard(tester);
          final board = find.byType(WaterBoardView);
          await tester.ensureVisible(board);
          await tester.pumpAndSettle();
          expect(controller.selected, TileType.straight);
          expect(controller.targets, isEmpty);

          // A real station tap leaves the road endpoint on the same frame.
          var frame = tester.widget<WaterBoardView>(board).frame!;
          final castlePoint = frame.camera.project(const Offset(3.5, 10.5));
          expect(frame.camera.cellAt(castlePoint), const Cell(3, 10));
          await tester.tapAt(tester.getTopLeft(board) + castlePoint);
          await tester.pumpAndSettle();
          expect(controller.placedSelection?.station?.key, 'vampirkastely');
          frame = tester.widget<WaterBoardView>(board).frame!;
          const endpoint = Cell(4, 8);
          var target = frame.visibleTargets.singleWhere(
            (value) => value.cell == endpoint,
          );
          expect(target.markerVisible, isTrue);
          expect(
            frame.camera.occlusions.any((rect) => rect.contains(target.center)),
            isFalse,
          );
          await _tap(tester, find.text('Bezárás'));
          await tester.ensureVisible(board);
          await tester.pumpAndSettle();
          frame = tester.widget<WaterBoardView>(board).frame!;
          target = frame.visibleTargets.singleWhere(
            (value) => value.cell == endpoint,
          );
          expect(target.markerVisible, isTrue);
          expect(
            frame.camera.occlusions.any((rect) => rect.contains(target.center)),
            isFalse,
          );
          expect(
            find.byKey(const ValueKey(('target', endpoint))),
            findsOneWidget,
          );
          expect(
            find.bySemanticsLabel(
              RegExp(r'9\. sor, 5\. oszlop, választható útvég'),
            ),
            findsOneWidget,
          );
          await tester.tapAt(tester.getTopLeft(board) + target.center);
          await tester.pumpAndSettle();
          expect(controller.target, endpoint);
          expect(store.counts[TileType.curve], 11);
          if (fullscreen) {
            await _tap(tester, find.byTooltip('Kanyar ×11'));
            await _tap(tester, find.text('Forgatás'));
            await _tap(tester, find.text('Lerakás'));
          } else {
            await _tap(tester, find.text('Kanyar ×11'));
            await _tap(tester, find.text('Forgatás'));
            await _tap(tester, find.text('Lerakom a lapkát'));
          }
          expect(store.counts[TileType.curve], 10);
          expect(
            store.roads.where((tile) => tile.column == 4 && tile.row == 8),
            hasLength(1),
          );
          expect(store.roads.last.type, TileType.curve);
          semantics.dispose();
          await tester.pumpWidget(const SizedBox());
          await controller.close();
          controller.dispose();
        },
      );
    }
  }
}
