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
  test('V2 navigation has semantic stations and one live breathing owner', () {
    final controller = File(
      'lib/features/panic/application/survival_controller.dart',
    ).readAsStringSync();
    final page = File(
      'lib/features/panic/presentation/survival_v2_page.dart',
    ).readAsStringSync();
    final legacy = File(
      'lib/features/panic/presentation/survival_page.dart',
    ).readAsStringSync();
    final breathing = File(
      'lib/features/panic/presentation/survival_breathing_circle.dart',
    ).readAsStringSync();
    final stations = File(
      'lib/features/panic/domain/survival_v2_station.dart',
    ).readAsStringSync();
    expect(controller, contains('SurvivalV2Station.writing'));
    expect(controller, contains('answerV2('));
    expect(page, contains('SurvivalV2Station.ordered'));
    expect(page, contains('_pager.view(['));
    expect(page, contains('WritingPagerController('));
    expect(page, isNot(contains("'Erősebb lett'")));
    expect(page, contains('SurvivalBreathingCircle('));
    expect(legacy, contains('SurvivalBreathingCircle('));
    expect(page, isNot(contains('AnimationController(')));
    expect(legacy, isNot(contains('AnimationController(')));
    expect(breathing, contains('AnimationController('));
    expect(breathing, contains('MediaQuery.disableAnimationsOf(context)'));
    expect(breathing, contains('AppLifecycleState.resumed'));
    expect(stations, isNot(contains('package:flutter/')));
    expect(stations, contains('writing(2,'));
    expect(stations, contains('breathe(4,'));
  });
  test('V2 background paging preserves the shared editor gesture boundary', () {
    final page = File(
      'lib/features/panic/presentation/survival_v2_page.dart',
    ).readAsStringSync();
    final pane = File(
      'lib/core/editor/presentation/writing_editor_pane.dart',
    ).readAsStringSync();
    expect(page, contains('wrapScroll: _swipeSurface'));
    expect(page, isNot(contains('protectHorizontalInput: true')));
    expect(page, contains('_swiping'));
    expect(pane, contains('widget.editor.hasSelection'));
    expect(pane, isNot(contains('protectHorizontalInput')));
    expect(pane, isNot(contains('SurvivalController')));
    expect(pane, isNot(contains('PanicStore')));
    expect(RegExp(r'\b_store\s*\.').hasMatch(page), isFalse);
  });
}
