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
  // Geometry uses app fonts in CI too; only image writing is optional.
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
  final mode = Platform.environment['HAJNAL_HISTORY_READER_CAPTURE'];
  if (mode != '1' &&
      (mode != 'post148' || !name.startsWith('post148-')) &&
      (mode != 'human150' || !name.startsWith('human150-'))) {
    return;
  }
  final destination = switch (mode) {
    'post148' => 'evidence/human148-after/history',
    'human150' => 'evidence/human150/history',
    _ => 'evidence/practice-history-v2',
  };
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('history-reader-capture')),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(destination).create(recursive: true);
    await File(
      '$destination/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}
