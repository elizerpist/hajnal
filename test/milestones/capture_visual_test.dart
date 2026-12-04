import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';
import 'water_page_test.dart' show MemoryBoard;

void main() {
  testWidgets('capture water board reference states', (tester) async {
    if (!Platform.environment.containsKey('CAPTURE_VIZ')) return;
    await tester.runAsync(() async {
      final font = FontLoader('Roboto')
        ..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf'));
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await font.load();
      await icons.load();
    });
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = WaterController(MemoryBoard());
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: RepaintBoundary(
          key: key,
          child: WaterPage(controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> capture(String name) async {
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File(
          'evidence/$name.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    await capture('viztabla-empty');
    await tester.tap(find.text('+1 lapka'));
    await tester.pumpAndSettle();
    var rect = tester.getRect(find.byKey(const Key('water-board')));
    await tester.tapAt(
      Offset(rect.right - rect.width / 14, rect.bottom - rect.height / 14),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kanyar ×0'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+1 lapka'));
    await tester.pumpAndSettle();
    rect = tester.getRect(find.byKey(const Key('water-board')));
    await tester.tapAt(
      Offset(rect.left + rect.width / 14, rect.top + rect.height / 14),
    );
    await tester.pumpAndSettle();
    await capture('viztabla-placed');
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });
}
