import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide WaterTile;
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'support/board_test_helpers.dart';

void main() {
  testWidgets(
    'manual capture survives closing console and records pan zoom and placement',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.runAsync(() async {
        await (FontLoader(
          'Roboto',
        )..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf'))).load();
        await (FontLoader(
          'MaterialIcons',
        )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
      });
      final db = HajnalDatabase(NativeDatabase.memory());
      final repo = WaterBoardRepository(db);
      await repo.load();
      await db.customStatement(
        'INSERT INTO water_milestones (key, "column", "row", size, reached) VALUES (?, ?, ?, ?, ?)',
        ['lookout', 2, 7, 1, 1],
      );
      await repo.add(TileType.straight);
      final c = WaterController(repo);
      final boundary = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(home: WaterPage(controller: c)),
        ),
      );
      await waitForWaterBoard(tester);
      Future<void> capture(String name) async {
        await tester.runAsync(() async {
          final box =
              boundary.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final image = await box.toImage(pixelRatio: 1);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await Directory('evidence/osveny-lag').create(recursive: true);
          await File(
            'evidence/osveny-lag/console-$name.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }

      await capture('compact');
      final terminal = tester.getRect(find.byTooltip('Diagnosztikai terminál'));
      final zoom = tester.getRect(find.byTooltip('Kicsinyítés'));
      expect(terminal.bottom, closeTo(zoom.top - 8, 1));
      final compactBoard = find.byType(WaterBoardView);
      final compactCamera = tester
          .widget<WaterBoardView>(compactBoard)
          .frame!
          .camera;
      expect(
        compactCamera.occlusions.any(
          (r) => r.contains(terminal.center - tester.getTopLeft(compactBoard)),
        ),
        isTrue,
      );
      await tester.tap(find.byTooltip('Teljes képernyős térkép'));
      await tester.pumpAndSettle();
      await capture('fullscreen');
      final fullTerminal = tester.getRect(
        find.byTooltip('Diagnosztikai terminál'),
      );
      final fullZoom = tester.getRect(find.byTooltip('Kicsinyítés'));
      expect(fullTerminal.bottom, closeTo(fullZoom.top - 8, 1));
      final fullBoard = find.byType(WaterBoardView);
      final fullCamera = tester.widget<WaterBoardView>(fullBoard).frame!.camera;
      expect(
        fullCamera.occlusions.any(
          (r) => r.contains(fullTerminal.center - tester.getTopLeft(fullBoard)),
        ),
        isTrue,
      );
      await tester.tap(find.byTooltip('Kompakt térkép'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Diagnosztikai terminál'));
      await tester.pumpAndSettle();
      await capture('console');
      expect(find.text('Térképnapló'), findsOneWidget);
      expect(find.text('Másolás a vágólapra'), findsOneWidget);
      expect(c.diagnostics!.recording, isFalse);
      await tester.tap(find.text('20 mp mérés indítása'));
      await tester.pump();
      await tester.tap(find.byTooltip('Bezárás').last);
      await tester.pumpAndSettle();
      expect(c.diagnostics!.recording, isTrue);
      await tester.ensureVisible(find.byTooltip('Nézet jobbra'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Nézet jobbra'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byTooltip('Nagyítás'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Nagyítás'));
      await tester.pumpAndSettle();
      c.zoomOut();
      c.move(-1, 0);
      await tester.pumpAndSettle();
      c.select(const Cell(3, 7));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Lerakom a lapkát'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lerakom a lapkát'));
      await tester.pumpAndSettle();
      expect((await repo.load()).tiles, hasLength(1));
      await tester.tap(find.byTooltip('Diagnosztikai terminál'));
      await tester.pumpAndSettle();
      for (var i = 0; i < 100; i++) {
        if (c.diagnostics!.operationLines.any(
          (line) => line.contains('Lerakás') && line.contains('rajz beadva'),
        )) {
          break;
        }
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump();
      }
      final records = c.diagnostics!.capture;
      final actions = records
          .where((r) => r['stage'] == 'pointer_down')
          .map((r) => r['action'])
          .toSet();
      expect(actions, {'pan', 'zoom', 'place'});
      final ids = records
          .where((r) => r['stage'] == 'pointer_down' && r['action'] == 'place')
          .map((r) => r['op'])
          .toSet();
      expect(ids.length, 1);
      expect(records.any((r) => r['stage'] == 'transaction_begin'), isTrue);
      expect(records.any((r) => r['stage'] == 'reachability_end'), isTrue);
      expect(
        c.diagnostics!.operationLines.any(
          (line) => line.contains('Lerakás') && line.contains('rajz beadva'),
        ),
        isTrue,
      );
      expect(find.text('Másolás a vágólapra'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await c.close();
      c.dispose();
      await db.close();
    },
  );
}
