import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('V4 keeps one editor and a read-only live practice projection', () {
    final controller = File(
      'lib/features/reflection/application/reflection_controller.dart',
    ).readAsStringSync();
    final repository = File(
      'lib/features/reflection/data/reflection_repository.dart',
    ).readAsStringSync();
    expect(controller, contains('ReflectionFocusMode'));
    expect(repository, contains('_practiceView('));
    final page = File(
      'lib/features/reflection/presentation/reflection_page.dart',
    ).readAsStringSync();
    expect(page, contains('seekTrackKey:'));
    expect('HajnalEditorController('.allMatches(page), hasLength(2));
    expect('HajnalEditorHost('.allMatches(page), hasLength(1));
    expect(page, isNot(contains('PracticeRepository(')));
  });
  test(
    'v2 reflection opts into the shared keyboard rail and keeps storage out of UI',
    () {
      final page = File(
        'lib/features/reflection/presentation/reflection_page.dart',
      ).readAsStringSync();
      expect(page, contains('keyboardOnlyRail: true'));
      expect(page, isNot(contains('railLeading:')));
      expect(page, contains('PageView('));
      expect(page, contains('AutomaticKeepAliveClientMixin'));
      expect(page, contains('HajnalImeVisibility.of(context)'));
      expect(page, contains('c.navigateTo(index)'));
      expect(page, isNot(contains('c.move(')));
      expect(page, isNot(contains('ReflectionRepository(')));
      expect(page, isNot(contains('PracticeRepository(')));
      final controller = File(
        'lib/features/reflection/application/reflection_controller.dart',
      ).readAsStringSync();
      expect(controller, contains('_store.openById('));
      expect(controller, isNot(contains('PracticeRepository(')));
      for (final forbidden in [
        'BuildContext',
        'dart:io',
        'hajnal_database',
        'showDialog(',
      ]) {
        expect(controller, isNot(contains(forbidden)), reason: forbidden);
      }
    },
  );
  test(
    'reflection keeps editor, inset, voice and storage at their existing boundaries',
    () {
      final page = File(
        'lib/features/reflection/presentation/reflection_page.dart',
      ).readAsStringSync();
      expect(page, isNot(contains('reflectionArtworks')));
      expect(page, isNot(contains('Image.asset(')));
      expect(page, isNot(contains('MediaQuery.viewInsetsOf')));
      expect('TextField('.allMatches(page), hasLength(1));
      expect(page, contains("Key('reflection-title')"));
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
