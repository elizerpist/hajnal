import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'reflection keeps editor, inset, voice and storage at their existing boundaries',
    () {
      final page = File(
        'lib/features/reflection/presentation/reflection_page.dart',
      ).readAsStringSync();
      expect(page, isNot(contains('reflectionArtworks')));
      expect(page, isNot(contains('Image.asset(')));
      expect(page, isNot(contains('MediaQuery.viewInsetsOf')));
      expect(page, isNot(contains('TextField(')));
      expect(page, isNot(contains('copyWith(prompt:')));
      expect('HajnalEditorController('.allMatches(page), hasLength(2));
      expect('HajnalEditorHost('.allMatches(page), hasLength(1));
      expect(page, contains('ReflectionVoiceButton('));
      expect(page, contains('ReflectionDawn('));
      for (final file in Directory(
        'lib/features/reflection/presentation',
      ).listSync().whereType<File>()) {
        final source = file.readAsStringSync();
        for (final forbidden in [
          'dart:io',
          '/data/',
          'MethodChannel',
          'QuillController(',
          'VoiceCoordinator(',
          'requestPermission(',
          'watchOwner(',
        ]) {
          expect(
            source,
            isNot(contains(forbidden)),
            reason: '${file.path}: $forbidden',
          );
        }
      }
    },
  );
}
