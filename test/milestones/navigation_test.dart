import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/app/bootstrap_controller.dart';
import 'package:hajnal/app/hajnal_app.dart';
import 'package:hajnal/features/recovery/application/recovery_store.dart';
import 'package:hajnal/features/reflection/presentation/reflection_page.dart';
import '../dashboard/dashboard_layout_test.dart' show Store, Picker;
import '../reflection/reflection_widget_test.dart' show MemoryReflection;
import 'support/board_test_helpers.dart';
import 'water_page_test.dart' show MemoryBoard;
import 'package:hajnal/features/milestones/presentation/board_metrics.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';

void main() {
  testWidgets(
    'dashboard entry opens water board and leaves summary interaction intact',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      if (Platform.environment.containsKey('CAPTURE_VIZ')) {
        await tester.runAsync(() async {
          final font = FontLoader('Roboto')
            ..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf'));
          final icons = FontLoader('MaterialIcons')
            ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
          await font.load();
          await icons.load();
        });
      }
      final captureKey = GlobalKey();
      final recovery = Store();
      final bootstrap = BootstrapController(recovery, DateTime.now);
      final reflection = MemoryReflection();
      final board = MemoryBoard();
      await tester.pumpWidget(
        RepaintBoundary(
          key: captureKey,
          child: HajnalApp(
            controller: bootstrap,
            picker: Picker(),
            reflection: reflection,
            waterBoard: board,
          ),
        ),
      );
      recovery.stream.add(ActiveRecovery(1, DateTime(2026, 1, 1)));
      await tester.pumpAndSettle();
      reflection.enabled.add(true);
      await tester.pumpAndSettle();
      if (Platform.environment.containsKey('CAPTURE_VIZ')) {
        await tester.runAsync(
          () => precacheImage(
            const AssetImage('assets/artwork/dashboard/placeholder.png'),
            tester.element(find.byKey(const Key('summary-card'))),
          ),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          final boundary =
              captureKey.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final image = await boundary.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(
            'evidence/viztabla-dashboard.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
      final entry = find.text('Mérföldkövek');
      final card = find.byKey(const Key('summary-card'));
      expect(
        tester.getBottomLeft(entry).dy,
        lessThan(tester.getTopLeft(card).dy),
      );
      expect(find.byKey(const Key('daily-reflection-entry')), findsOneWidget);
      BoardMetrics.enabled = true;
      BoardMetrics.reset();
      addTearDown(() => BoardMetrics.enabled = false);
      await tester.tap(entry);
      await tester.pumpAndSettle();
      await waitForWaterBoard(tester);
      final pictures = tester
          .widget<WaterBoardView>(find.byType(WaterBoardView).first)
          .pictures;
      await tester.tap(find.byTooltip('Diagnosztikai terminál').first);
      await tester.pumpAndSettle();
      final opening = find.textContaining('Mérföldkövek megnyitása');
      expect(opening, findsOneWidget);
      expect(tester.widget<Text>(opening).data, contains('felület'));
      expect(tester.widget<Text>(opening).data, contains('rajz beadva'));
      expect(BoardMetrics.templateBuilds, 0);
      await tester.tap(find.byTooltip('Bezárás').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(entry);
      await tester.pumpAndSettle();
      await waitForWaterBoard(tester);
      expect(
        tester
            .widget<WaterBoardView>(find.byType(WaterBoardView).first)
            .pictures,
        same(pictures),
      );
      expect(BoardMetrics.templateBuilds, 0);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('daily-reflection-entry')));
      await tester.pumpAndSettle();
      expect(find.byType(ReflectionPage), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.drag(card, const Offset(0, -80));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(card).dy, lessThan(600));
      await tester.pumpWidget(const SizedBox());
      bootstrap.dispose();
      await recovery.stream.close();
      await reflection.enabled.close();
    },
  );
}
