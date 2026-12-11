import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/board_diagnostics.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';
import 'support/board_test_helpers.dart';
import 'support/osveny_fixture.dart';

void main() {
  testWidgets(
    'water control is session only and retains terrain and game state',
    (tester) async {
      final controller = WaterController(OsvenyMemoryStore(osvenyFixture(8)));
      final trace = BoardDiagnostics();
      await tester.pumpWidget(
        MaterialApp(
          home: WaterPage(controller: controller, diagnostics: trace),
        ),
      );
      await waitForWaterBoard(tester, complete: true);
      await tester.tap(find.text('Alkony'));
      await tester.pumpAndSettle();
      await waitForWaterBoard(tester, complete: true);
      final state = controller.state;
      final geometry = tester
          .widget<ForestGround>(find.byType(ForestGround))
          .geometry;
      expect(
        find.byKey(const Key('decorative-water-background')),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Diagnosztikai terminál'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dekoratív vízháttér'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Bezárás'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('decorative-water-background')),
        findsNothing,
      );
      expect(controller.state, same(state));
      expect(
        tester.widget<ForestGround>(find.byType(ForestGround)).geometry,
        same(geometry),
      );
      await tester.tap(find.byTooltip('Diagnosztikai terminál'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('20 mp mérés indítása'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Bezárás'));
      await tester.pumpAndSettle();
      expect(
        jsonDecode(trace.report)['header']['decorativeWaterEnabled'],
        isFalse,
      );
      trace.stop();
      await tester.pumpWidget(const SizedBox());
      await controller.close();
      controller.dispose();
    },
  );
}
