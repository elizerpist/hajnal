import 'historical_board_fixture.dart';
import 'support/board_test_helpers.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';

void main() {
  testWidgets(
    'world identities follow tiles and targets on the first moved frame',
    (tester) async {
      final db = HajnalDatabase(NativeDatabase.memory());
      await installHistoricalRoot(db);
      final store = WaterBoardRepository(db);
      await store.setPerspective(true);
      await store.add(TileType.straight);
      await store.add(TileType.straight);
      expect(await store.place(5, 6, TileType.straight, 0), PlaceResult.placed);
      final controller = WaterController(store);
      await controller.refresh();
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 350,
                child: AnimatedBuilder(
                  animation: Listenable.merge([
                    controller,
                    controller.cameraChanges,
                  ]),
                  builder: (context, child) => WaterBoardView(
                    controller: controller,
                    onOpenCinema: () {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await waitForWaterBoard(tester);
      expect(find.byKey(const ValueKey(('tile', Cell(5, 6)))), findsOneWidget);
      expect(
        find.byKey(const ValueKey(('target', Cell(6, 6)))),
        findsOneWidget,
      );
      final initial = tester.getTopLeft(
        find.byKey(const ValueKey(('tile', Cell(5, 6)))),
      );
      controller.move(1, 0);
      await tester.pump();
      expect(find.byKey(const ValueKey(('tile', Cell(5, 6)))), findsOneWidget);
      expect(
        find.byKey(const ValueKey(('target', Cell(6, 6)))),
        findsOneWidget,
      );
      final moved = tester.getTopLeft(
        find.byKey(const ValueKey(('tile', Cell(5, 6)))),
      );
      expect(moved.dx, lessThan(initial.dx));
      await tester.pumpWidget(const SizedBox());
      await controller.close();
      controller.dispose();
      await db.close();
    },
  );
}
