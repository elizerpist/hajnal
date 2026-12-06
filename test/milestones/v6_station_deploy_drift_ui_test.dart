import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

import 'support/board_test_helpers.dart';

const _stationNames = <String, String>{
  'lookout': 'Kilátó',
  'garden_cinema': 'Kertmozi',
  'holdsteg': 'Holdstég',
  'fenyszovo': 'Fényszövő',
  'vampirkastely': 'Vámpírkastély',
};

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await waitForWaterBoard(tester);
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  expect(finder.hitTestable(), findsOneWidget);
  await tester.tap(finder);
  await tester.pumpAndSettle();
  await waitForWaterBoard(tester);
}

void main() {
  for (final fullscreen in [false, true]) {
    testWidgets(
      'one size tap deploys all 15 station sizes via Drift: fullscreen=$fullscreen',
      (tester) async {
        rootBundle.evict(forestCatalogAsset);
        tester.view.physicalSize = const Size(412, 892);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final db = HajnalDatabase(NativeDatabase.memory());
        final repo = WaterBoardRepository(db, choose: (_) => 0);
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
        }

        for (final entry in _stationNames.entries) {
          for (final size in [1, 2, 3]) {
            final scenario = '${entry.key} $size fullscreen=$fullscreen';
            // Isolate each case: only the required lookout fixture may preexist.
            await db.customStatement('DELETE FROM water_milestones');
            if (entry.key != 'lookout') {
              await db.customStatement(
                'INSERT INTO water_milestones (key, "column", "row", size, reached) VALUES (?, ?, ?, ?, ?)',
                ['lookout', 2, 7, 1, 1],
              );
            }
            await db.customStatement(
              'UPDATE water_game SET revision = revision + 1 WHERE id = 1',
            );
            await controller.refresh();
            await tester.pumpAndSettle();
            await waitForWaterBoard(tester);
            final before = await repo.load();
            expect(
              before.stations.containsKey(entry.key),
              isFalse,
              reason: scenario,
            );
            final button = fullscreen
                ? find.byTooltip(entry.value)
                : find.widgetWithText(
                    OutlinedButton,
                    '${entry.value} lerakása',
                  );
            await _tap(tester, button);
            final sizeButton = find.widgetWithText(
              OutlinedButton,
              '$size×$size',
            );
            expect(sizeButton, findsOneWidget, reason: scenario);
            // This single tap both chooses the size and commits the deployment.
            await _tap(tester, sizeButton);
            final rows = await db
                .customSelect(
                  'SELECT key, size FROM water_milestones ORDER BY key',
                )
                .get();
            final inserted = rows
                .where((row) => row.read<String>('key') == entry.key)
                .toList();
            expect(inserted.length, 1, reason: scenario);
            expect(inserted.single.read<int>('size'), size, reason: scenario);
            expect(rows.length, before.stations.length + 1, reason: scenario);
            final after = await repo.load();
            expect(after.revision, before.revision + 1, reason: scenario);
            expect(
              controller.state!.stations[entry.key]!.size,
              size,
              reason: scenario,
            );
            expect(controller.message, isNull, reason: scenario);
            expect(tester.takeException(), isNull, reason: scenario);
          }
        }
        await tester.pumpWidget(const SizedBox());
        await controller.close();
        controller.dispose();
        await db.close();
      },
    );
  }
}
