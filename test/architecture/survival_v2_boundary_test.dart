import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'reflection and panic use one full page writing geometry and mode control',
    () {
      final shell = File(
        'lib/core/editor/presentation/full_page_writing_shell.dart',
      );
      expect(
        shell.existsSync(),
        isTrue,
        reason: 'Shared shell must precede V2 renderer',
      );
      if (!shell.existsSync()) return;
      final source = shell.readAsStringSync();
      expect(source, contains('HajnalImeHeaderMotion('));
      expect(source, contains('HajnalEditorHost('));
      for (final forbidden in [
        'features/reflection/',
        'features/panic/',
        'Timer(',
        'AnimationController(',
        'Repository',
        'Database',
      ]) {
        expect(source, isNot(contains(forbidden)));
      }
      final reflection = File(
        'lib/features/reflection/presentation/reflection_page.dart',
      ).readAsStringSync();
      expect(reflection, contains('FullPageWritingShell('));
      expect(reflection, contains('WritingEditorPane('));
      expect(reflection, contains('WritingFocusModeButton('));
      expect(reflection, isNot(contains('HajnalImeHeaderMotion(')));
      final pane = File(
        'lib/core/editor/presentation/writing_editor_pane.dart',
      ).readAsStringSync();
      expect(pane, contains('HajnalEditor('));
      for (final forbidden in [
        'features/',
        'VoiceOwner.reflection',
        'VoiceCoordinator(',
        'Repository',
        'Database',
      ]) {
        expect(pane, isNot(contains(forbidden)));
      }
    },
  );
}
