import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/editor/domain/editor_document.dart';
import 'package:hajnal/core/editor/presentation/hajnal_editor.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';

void main() {
  testWidgets('common color buttons use stripe-free glyphs and one indicator', (
    tester,
  ) async {
    final editor = HajnalEditorController(EditorDocument.open(null, 'színek'));
    addTearDown(editor.dispose);
    await tester.runAsync(() async {
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        localizationsDelegates: const [
          quill.FlutterQuillLocalizations.delegate,
        ],
        home: RepaintBoundary(
          key: const Key('color-glyph-capture'),
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(800, 600),
              viewInsets: EdgeInsets.only(bottom: 240),
            ),
            child: Scaffold(
              resizeToAvoidBottomInset: false,
              body: HajnalEditorHost(
                controller: editor,
                keyboardOnlyRail: true,
                child: HajnalEditor(controller: editor, onChanged: (_) {}),
              ),
            ),
          ),
        ),
      ),
    );
    final field = tester.widget<quill.QuillEditor>(
      find.byType(quill.QuillEditor),
    );
    const selection = TextSelection(baseOffset: 0, extentOffset: 6);
    field.controller.updateSelection(selection, quill.ChangeSource.local);
    field.controller.formatSelection(
      quill.Attribute.clone(quill.Attribute.color, '#6549C3'),
    );
    field.controller.formatSelection(
      quill.Attribute.clone(quill.Attribute.background, '#FFE082'),
    );
    await tester.pumpAndSettle();

    final capture = Platform.environment['HAJNAL_V4_EDITOR_CAPTURE'];
    if (capture != null) {
      for (final (label, name) in [
        ('Betűszín', 'text'),
        ('Kiemelőszín', 'highlight'),
      ]) {
        final button = find.byTooltip(label);
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const Key('color-glyph-capture')),
        );
        final rect = tester
            .getRect(button)
            .shift(-boundary.localToGlobal(Offset.zero));
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 1);
          final recorder = ui.PictureRecorder();
          final canvas = Canvas(recorder);
          canvas.drawImageRect(
            image,
            rect,
            Offset.zero & (rect.size * 6),
            Paint()..filterQuality = FilterQuality.none,
          );
          final picture = recorder.endRecording();
          final crop = await picture.toImage(
            (rect.width * 6).round(),
            (rect.height * 6).round(),
          );
          final bytes = await crop.toByteData(format: ui.ImageByteFormat.png);
          final directory = Directory('evidence/napi-reflexio-v4/editor');
          await directory.create(recursive: true);
          await File(
            '${directory.path}/$capture-$name.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
          crop.dispose();
          picture.dispose();
        });
      }
    }

    for (final (label, glyph, key, color) in [
      ('Betűszín', Icons.text_fields, 'color', const Color(0xff6549c3)),
      ('Kiemelőszín', Icons.highlight, 'background', const Color(0xffffe082)),
    ]) {
      final button = find.byTooltip(label);
      expect(
        tester
            .widget<Icon>(
              find.descendant(of: button, matching: find.byType(Icon)),
            )
            .icon,
        glyph,
      );
      final indicator = find.descendant(
        of: button,
        matching: find.byKey(Key('editor-color-indicator-$key')),
      );
      expect(indicator, findsOneWidget);
      final stripe = tester.widget<Container>(
        find.descendant(of: indicator, matching: find.byType(Container)),
      );
      expect((stripe.decoration! as BoxDecoration).color, color);
    }
    expect(field.controller.selection, selection);
    expect(tester.takeException(), isNull);
  });
}
