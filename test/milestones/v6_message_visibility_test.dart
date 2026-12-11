import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

import 'support/board_test_helpers.dart';
import 'water_page_test.dart' show MemoryBoard;

class _ErrorsBoard extends MemoryBoard {
  bool failAdd = false;
  bool rejectPlace = false;

  @override
  Future<void> add(TileType type) async {
    if (failAdd) throw StateError('injected write failure');
    await super.add(type);
  }

  @override
  Future<PlaceResult> place(
    int column,
    int row,
    TileType type,
    int turns, {
    int? expectedRevision,
  }) async {
    if (rejectPlace) return PlaceResult.occupied;
    return super.place(
      column,
      row,
      type,
      turns,
      expectedRevision: expectedRevision,
    );
  }
}

void main() {
  for (final fullscreen in [false, true]) {
    testWidgets(
      'errors remain visible and routine play stays quiet in fullscreen=$fullscreen',
      (tester) async {
        rootBundle.evict(forestCatalogAsset);
        tester.view.physicalSize = const Size(412, 892);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final semantics = tester.ensureSemantics();
        final store = _ErrorsBoard();
        final controller = WaterController(store);
        await tester.pumpWidget(
          MaterialApp(
            theme: hajnalTheme(),
            home: WaterPage(controller: controller),
          ),
        );
        await waitForWaterBoard(tester);
        if (fullscreen) {
          await tester.tap(find.byTooltip('Teljes képernyős térkép'));
          await tester.pumpAndSettle();
          await waitForWaterBoard(tester);
        }

        // A regular addition/placement and selecting an empty stock stay silent.
        await controller.add();
        await tester.pumpAndSettle();
        expect(controller.message, isNull);
        await controller.confirm();
        await tester.pumpAndSettle();
        controller.selectType(TileType.curve);
        await tester.pumpAndSettle();
        expect(controller.message, isNull);
        for (final text in [
          'Elfogyott ez a lapka',
          'Megérkeztél',
          'Válaszd ki, melyik ágon folytatod',
          'Koppints a mozi vásznára',
        ]) {
          expect(find.textContaining(text), findsNothing);
          expect(find.bySemanticsLabel(RegExp(text)), findsNothing);
        }

        store.failAdd = true;
        await controller.add();
        await tester.pumpAndSettle();
        final failure = find.text('Nem sikerült menteni. Próbáld újra.');
        expect(failure, findsOneWidget);
        expect(
          find.bySemanticsLabel(RegExp('Nem sikerült menteni')),
          findsOneWidget,
        );
        expect(
          find.ancestor(
            of: failure,
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Semantics && widget.properties.liveRegion == true,
            ),
          ),
          findsWidgets,
        );

        store.failAdd = false;
        controller.selectType(TileType.straight);
        await controller.add();
        await tester.pumpAndSettle();
        final target = controller.targets.keys.first;
        controller.select(target);
        store.rejectPlace = true;
        await controller.confirm();
        await tester.pumpAndSettle();
        expect(find.textContaining('útvég megváltozott'), findsOneWidget);
        await waitForWaterBoard(tester);

        final reset = fullscreen
            ? find.byTooltip('Pálya visszaállítása')
            : find.text('Reset');
        await tester.tap(reset);
        await tester.pumpAndSettle();
        expect(find.text('Visszaállítod a pályát?'), findsOneWidget);
        await tester.tap(find.text('Mégse'));
        await tester.pumpAndSettle();
        await waitForWaterBoard(tester, complete: true);
        semantics.dispose();
        await tester.pumpWidget(const SizedBox());
        await controller.close();
        controller.dispose();
      },
    );
  }
}
