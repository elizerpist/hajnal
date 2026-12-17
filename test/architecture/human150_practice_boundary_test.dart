import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'starter is neutral rendering; practice keeps the controller write path',
    () {
      final row = File(
        'lib/core/editor/presentation/starter_question_row.dart',
      ).readAsStringSync();
      expect(row, contains('extends StatelessWidget'));
      for (final forbidden in [
        '/features/',
        'TextEditingController',
        'setState(',
        'Repository',
        'PracticeController',
        'onHorizontalDrag',
        'Color(0x',
      ]) {
        expect(row, isNot(contains(forbidden)), reason: forbidden);
      }
      final editor = File(
        'lib/features/practice/presentation/practice_editor.dart',
      ).readAsStringSync();
      expect(editor, contains('StarterQuestionRow('));
      expect(editor, contains('promptKind: widget.card?.promptKind'));
      for (final forbidden in [
        'promptPrefix(',
        'insertedPrefix',
        '_promptTile(',
        'labelText:',
        'PracticeVisual.field(',
        'controller.remove(',
      ]) {
        expect(editor, isNot(contains(forbidden)), reason: forbidden);
      }
      for (final file in Directory(
        'lib/features/practice/presentation',
      ).listSync().whereType<File>()) {
        for (final forbidden in [
          '/data/',
          'core/database/',
          'package:drift/',
          'dart:io',
          'package:http/',
          'SharedPreferences',
        ]) {
          expect(
            file.readAsStringSync(),
            isNot(contains(forbidden)),
            reason: '${file.path}: $forbidden',
          );
        }
      }
      final snapshot = File(
        'lib/features/practice/presentation/practice_snapshot_surface.dart',
      ).readAsStringSync();
      expect(snapshot, contains('this.scrollText = false'));
      expect(snapshot, isNot(contains('onHorizontalDrag')));
    },
  );
}
