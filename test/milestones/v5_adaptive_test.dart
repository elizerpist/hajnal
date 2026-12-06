import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

import 'support/board_test_helpers.dart';

void main() {
  for (final (size, padding, scale) in [
    (const Size(280, 568), const EdgeInsets.only(top: 24), 1.0),
    (const Size(640, 240), const EdgeInsets.only(top: 24, left: 20), 1.0),
    (const Size(360, 800), const EdgeInsets.only(top: 24), 2.0),
  ]) {
    testWidgets(
      'fullscreen controls remain accessible at $size, scale $scale',
      (tester) async {
        rootBundle.evict(forestCatalogAsset);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final db = HajnalDatabase(NativeDatabase.memory());
        final controller = WaterController(WaterBoardRepository(db));
        await tester.pumpWidget(
          MaterialApp(
            theme: hajnalTheme(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                padding: padding,
                textScaler: TextScaler.linear(scale),
              ),
              child: child!,
            ),
            home: WaterPage(controller: controller),
          ),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byType(WaterBoardView, skipOffstage: false),
        );
        await tester.pumpAndSettle();
        await waitForWaterBoard(tester);
        expect(tester.takeException(), isNull, reason: 'compact');
        final compact = tester.widget<WaterBoardView>(
          find.byType(WaterBoardView),
        );
        final compactCellSize = compact.frame!.camera.calibrationSide;
        await tester.ensureVisible(find.byTooltip('Teljes képernyős térkép'));
        await tester.tap(find.byTooltip('Teljes képernyős térkép'));
        await tester.pumpAndSettle();
        await waitForWaterBoard(tester);
        expect(find.byTooltip('Kompakt térkép'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'fullscreen');
        final full = tester.widget<WaterBoardView>(find.byType(WaterBoardView));
        expect(full.frame!.camera.calibrationSide, compactCellSize);
        await tester.tap(find.byTooltip('Kilátó'));
        await tester.pumpAndSettle();
        expect(find.text('1×1'), findsOneWidget);
        expect(find.text('2×2'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'station panel');
        await tester.pumpWidget(const SizedBox());
        await controller.close();
        controller.dispose();
        await db.close();
      },
    );
  }
}
