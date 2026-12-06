import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/board_diagnostics.dart';
import 'package:hajnal/features/milestones/presentation/board_diagnostic_console.dart';

void main() {
  testWidgets('LOGS never serializes and frozen report is prepared once', (
    tester,
  ) async {
    final session = BoardDiagnostics();
    addTearDown(session.dispose);
    session.start({'appSha': 'r03-test'});
    for (var i = 0; i < 1100; i++) {
      session.event('test', 'record', data: {'index': i});
    }
    String? copied;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = call.arguments['text'] as String;
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    Widget console() => MaterialApp(
      home: Scaffold(
        body: BoardDiagnosticConsole(
          session: session,
          start: () => session.start({'appSha': 'r03-test'}),
          stop: session.stop,
        ),
      ),
    );
    await tester.pumpWidget(console());
    await tester.pump(const Duration(milliseconds: 200));
    session.event('test', 'refresh');
    await tester.pump(const Duration(milliseconds: 200));
    expect(session.reportSerializations, 0);
    await tester.pumpWidget(const SizedBox());
    expect(session.panelVisible, false);
    session.event('test', 'while_hidden');
    await tester.pump(const Duration(milliseconds: 200));
    expect(session.reportSerializations, 0);

    await tester.pumpWidget(console());
    await tester.tap(find.text('STOP CAPTURE'));
    await tester.pump();
    await tester.tap(find.text('PHYSICAL REPORT'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final preview = find.byKey(const ValueKey('board-report-preview'));
    for (var i = 0; i < 400 && preview.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
    }
    expect(
      preview,
      findsOneWidget,
      reason:
          'serializations=${session.reportSerializations}, '
          'loading=${find.byType(CircularProgressIndicator).evaluate().length}, '
          'error=${find.text("A jelentés nem készíthető el.").evaluate().length}',
    );
    expect(session.reportSerializations, 1);
    await tester.tap(find.text('Jelentés másolása'));
    await tester.pump();
    final report = copied;
    expect(report, isNotNull);
    expect((jsonDecode(report!) as Map)['header']['appSha'], 'r03-test');
    expect(copied, report);
    expect(session.reportSerializations, 1);
    await tester.tap(find.text('LOGS'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.ensureVisible(find.text('COPY FROZEN CAPTURE'));
    await tester.pump();
    copied = null;
    await tester.tap(find.text('COPY FROZEN CAPTURE'));
    await tester.pump();
    expect(copied, isNotNull);
    expect(copied, report);
    expect(session.reportSerializations, 1);
    await tester.pumpWidget(const SizedBox());
  });
}
