import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:hajnal/core/editor/presentation/hajnal_editor.dart';
import 'package:hajnal/core/editor/presentation/full_page_writing_shell.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';

Future<void> drainWritingOperation(
  WidgetTester tester,
  Future<void> Function() operation,
  String owner,
) async {
  await tester.runAsync(() => operation().timeout(const Duration(seconds: 5)));
  expect(
    tester.takeException(),
    isNull,
    reason: '$owner must complete its operation and drain its subscriptions',
  );
}

Future<void> loadWritingVisualFonts(WidgetTester tester) async {
  // Geometry uses the app fonts in CI too; only artifact writing is optional.
  await tester.runAsync(() async {
    await (FontLoader(
      'Roboto',
    )..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf'))).load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
}

Widget writingVisualFrame(
  Widget child, {
  Stream<Object?>? insets,
  double bottom = 24,
  double textScale = 1,
  bool reduced = false,
  TargetPlatform platform = TargetPlatform.android,
}) => HajnalImeInsets(
  stream: insets,
  child: RepaintBoundary(
    key: const Key('writing-visual-capture'),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: hajnalTheme().copyWith(platform: platform),
      locale: const Locale('hu'),
      supportedLocales: const [Locale('hu')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          padding: EdgeInsets.only(top: 24, bottom: bottom),
          viewPadding: EdgeInsets.only(top: 24, bottom: bottom),
          textScaler: TextScaler.linear(textScale),
          disableAnimations: reduced,
        ),
        child: child!,
      ),
      home: child,
    ),
  ),
);

Future<void> captureWritingFrame(
  WidgetTester tester,
  String name, {
  String directory = 'tulelocsomag-v2/flow',
}) async {
  final capture = Platform.environment['HAJNAL_P2_VISUAL_CAPTURE'];
  if (capture != '1' && capture != directory) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('writing-visual-capture')),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory('evidence/$directory').create(recursive: true);
    await File(
      'evidence/$directory/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

Map<String, List<double>> writingGeometry(WidgetTester tester) {
  final result = <String, List<double>>{};
  final mode = find.byType(WritingFocusModeButton, skipOffstage: false);
  expect(mode, findsOneWidget);
  final modeRect = tester.getRect(mode);
  result['focus-mode-switch'] = [
    modeRect.left,
    modeRect.top,
    modeRect.width,
    modeRect.height,
  ];
  for (final name in [
    'reflection-header-motion',
    'reflection-title',
    'editor-host-clip',
    'editor-rail',
    'reflection-voice-fab-area',
  ]) {
    final finder = find.byKey(Key(name), skipOffstage: false);
    if (finder.evaluate().length != 1) continue;
    final rect = tester.getRect(finder);
    result[name] = [rect.left, rect.top, rect.width, rect.height];
  }
  final primary = find.byType(FilledButton, skipOffstage: false);
  if (primary.evaluate().length == 1) {
    final rect = tester.getRect(primary);
    result['primary-cta'] = [rect.left, rect.top, rect.width, rect.height];
  }
  final document = find.byType(quill.QuillEditor).hitTestable();
  expect(document, findsOneWidget);
  final rect = tester.getRect(document);
  result['document-editor'] = [rect.left, rect.top, rect.width, rect.height];
  return result;
}
