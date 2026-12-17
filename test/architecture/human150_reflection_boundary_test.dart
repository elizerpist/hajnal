import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'reflection starter and practice completion use their shared owners',
    () {
      final pane = File(
        'lib/core/editor/presentation/writing_editor_pane.dart',
      ).readAsStringSync();
      expect(pane, contains('StarterQuestionRow('));
      final page = File(
        'lib/features/reflection/presentation/reflection_page.dart',
      ).readAsStringSync();
      expect(page, contains('scrollText: true'));
      expect(page, contains('practiceCompletionAllowed'));
      for (final forbidden in [
        'core/database/',
        '/data/',
        'customStatement(',
        'MethodChannel',
      ]) {
        expect(page, isNot(contains(forbidden)), reason: forbidden);
      }
      final rules = File(
        'lib/features/reflection/domain/practice_answer_rules.dart',
      ).readAsStringSync();
      for (final forbidden in [
        'package:flutter/',
        'dart:io',
        'package:drift/',
      ]) {
        expect(rules, isNot(contains(forbidden)), reason: forbidden);
      }
    },
  );
}
