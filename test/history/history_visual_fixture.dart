import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';

Widget historyVisualFrame(Widget child, {double textScale = 1}) =>
    RepaintBoundary(
      key: const Key('history-reader-capture'),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: hajnalTheme(),
        locale: const Locale('hu'),
        supportedLocales: const [Locale('hu')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(body: child),
      ),
    );

Future<void> loadHistoryVisualFonts(WidgetTester tester) async {
  if (Platform.environment['HAJNAL_HISTORY_READER_CAPTURE'] != '1') return;
  await tester.runAsync(() async {
    await (FontLoader(
      'Roboto',
    )..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf'))).load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
}

Future<void> captureHistoryFrame(WidgetTester tester, String name) async {
  if (Platform.environment['HAJNAL_HISTORY_READER_CAPTURE'] != '1') return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('history-reader-capture')),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory('evidence/practice-history-v2').create(recursive: true);
    await File(
      'evidence/practice-history-v2/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}
