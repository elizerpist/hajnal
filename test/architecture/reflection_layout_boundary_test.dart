import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('V5 consumes one IME transition and clears every gesture lifecycle', () {
    final page = File(
      'lib/features/reflection/presentation/reflection_page.dart',
    ).readAsStringSync();
    expect(page, contains('HajnalImeVisibility.transitionOf(context)'));
    expect(page, contains('_resetSwipe('));
    expect(page, isNot(contains('final minimum = focus')));
    expect(page, contains("Key('reflection-header-motion')"));
    expect('_titleField(style,'.allMatches(page), hasLength(1));
  });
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
    'practice answers have one bound-ID write path and no live snapshot mutation',
    () {
      final repository = File(
        'lib/features/reflection/data/reflection_repository.dart',
      ).readAsStringSync();
      final controller = File(
        'lib/features/reflection/application/reflection_controller.dart',
      ).readAsStringSync();
      expect(repository, contains('savePracticeAnswer('));
      expect(repository, isNot(contains('practiceSnapshot: Value(')));
      expect(controller, contains('DraftSaver<ReflectionPracticeAnswer>'));
      expect(controller, contains('_store.savePracticeAnswer('));
      expect(controller, isNot(contains('_store.openById(entry!.id)')));
      final schema = File(
        'lib/core/database/hajnal_database.dart',
      ).readAsStringSync();
      final table = schema
          .split('class ReflectionPracticeAnswers extends Table')
          .last
          .split('class ')
          .first;
      expect(table, contains('reflectionId'));
      expect(table, isNot(contains('PracticeCards')));
    },
  );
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
