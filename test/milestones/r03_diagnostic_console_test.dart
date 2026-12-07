import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/board_diagnostics.dart';
import 'package:hajnal/features/milestones/presentation/board_diagnostic_console.dart';

void main() {
  testWidgets(
    'one scrollable operation list and one copy button export the visible rows',
    (tester) async {
      if (Platform.environment.containsKey('CAPTURE_R04')) {
        await (FontLoader(
          'Roboto',
        )..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf'))).load();
        await (FontLoader(
          'MaterialIcons',
        )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
      }
      final session = BoardDiagnostics()
        ..startAutomatic({'appSha': 'r04-test'});
      addTearDown(session.dispose);
      final op = session.accept('panel_open');
      final screenshot = GlobalKey();
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      String? copied;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = call.arguments['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await tester.pumpWidget(
        RepaintBoundary(
          key: screenshot,
          child: MaterialApp(
            home: Scaffold(
              body: BoardDiagnosticConsole(
                session: session,
                start: () {},
                stop: session.stop,
                openOperation: op,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Térképnapló'), findsOneWidget);
      expect(find.byType(ListView), findsOneWidget);
      expect(find.text('Másolás a vágólapra'), findsOneWidget);
      expect(find.byType(TabBar), findsNothing);
      if (Platform.environment.containsKey('CAPTURE_R04')) {
        await tester.runAsync(() async {
          final render =
              screenshot.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final image = await render.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(
            'evidence/r04-map-log.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
      await tester.tap(find.text('Másolás a vágólapra'));
      await tester.pump();
      expect(copied, session.shortReport);
      expect(copied, contains(session.operationLines.single));
      expect(utf8.encode(copied!).length, lessThanOrEqualTo(8192));
      expect(find.text('Másolva'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
