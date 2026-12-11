import 'dart:io';
import 'dart:ui' as ui;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';
import 'station_candidate_scan_test.dart' show fragmentedRoads;
import 'station_deployment_contract_test.dart' show installStationFixture;
import 'support/board_test_helpers.dart';

void main() {
  for (final fullscreen in [false, true]) {
    for (final textScale in [1.0, 1.8]) {
      testWidgets(
        'fragmented picker shows fit without a failed deployment, fullscreen=$fullscreen textScale=$textScale',
        (tester) async {
          await tester.runAsync(() async {
            await (FontLoader('Roboto')
                  ..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf')))
                .load();
            await (FontLoader('MaterialIcons')
                  ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
                .load();
          });
          tester.view.physicalSize = const Size(412, 892);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final db = HajnalDatabase(NativeDatabase.memory());
          final repo = WaterBoardRepository(db);
          await repo.load();
          await installStationFixture(db, fragmentedRoads());
          final controller = WaterController(repo);
          final boundary = GlobalKey();
          await tester.pumpWidget(
            RepaintBoundary(
              key: boundary,
              child: MaterialApp(
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(textScale)),
                  child: child!,
                ),
                home: WaterPage(controller: controller),
              ),
            ),
          );
          await waitForWaterBoard(tester, complete: true);
          if (fullscreen) {
            await tester.tap(find.byTooltip('Teljes képernyős térkép'));
            await tester.pumpAndSettle();
            await waitForWaterBoard(tester, complete: true);
          }
          final station = fullscreen
              ? find.byTooltip('Holdstég')
              : find.widgetWithText(OutlinedButton, 'Holdstég lerakása');
          await tester.ensureVisible(station);
          await tester.tap(station);
          await tester.pumpAndSettle();
          final one = find.widgetWithText(OutlinedButton, '1×1');
          final two = find.widgetWithText(OutlinedButton, '2×2');
          final three = find.widgetWithText(OutlinedButton, '3×3');
          expect(tester.widget<OutlinedButton>(one).onPressed, isNotNull);
          expect(tester.widget<OutlinedButton>(two).onPressed, isNull);
          expect(tester.widget<OutlinedButton>(three).onPressed, isNull);
          expect(find.text('Elfér'), findsOneWidget);
          expect(find.text('Nem fér el'), findsNWidgets(2));
          expect(controller.message, isNull);
          expect(controller.lastStationDeployment, isNull);
          expect(controller.state!.stations.containsKey('holdsteg'), isFalse);
          expect(tester.takeException(), isNull);
          if (fullscreen && textScale == 1) {
            await tester.runAsync(() async {
              final render =
                  boundary.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary;
              final image = await render.toImage();
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final directory = Directory('evidence/osveny-hotpaths-holdsteg')
                ..createSync(recursive: true);
              await File(
                '${directory.path}/holdsteg-fragmented-picker.png',
              ).writeAsBytes(bytes!.buffer.asUint8List());
              image.dispose();
            });
          }
          await tester.pumpWidget(const SizedBox());
          await controller.close();
          controller.dispose();
          await db.close();
        },
      );
    }
  }
}
