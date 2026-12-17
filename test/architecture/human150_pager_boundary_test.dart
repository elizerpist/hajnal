import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Reflection and Survival share one drag, settle and edge owner', () {
    final pager = File(
      'lib/core/editor/presentation/writing_pager.dart',
    ).readAsStringSync();
    for (final feature in ['reflection', 'panic']) {
      final page = File(
        feature == 'reflection'
            ? 'lib/features/reflection/presentation/reflection_page.dart'
            : 'lib/features/panic/presentation/survival_v2_page.dart',
      ).readAsStringSync();
      expect(page, contains('WritingPagerController('));
      expect(page, isNot(contains('HorizontalDragGestureRecognizer')));
      expect(page, isNot(contains('onHorizontalDragUpdate:')));
      expect(page, isNot(contains('animateToPage(')));
    }
    expect(pager, contains('HorizontalDragGestureRecognizer'));
    expect(pager, contains('Duration(milliseconds: 240)'));
    expect(pager, contains('screenWidth - 24'));
    for (final forbidden in [
      '/features/',
      'dart:io',
      'Repository',
      'VoiceCoordinator(',
      'DraftSaver',
    ]) {
      expect(pager, isNot(contains(forbidden)), reason: forbidden);
    }
    final survival = File(
      'lib/features/panic/presentation/survival_v2_page.dart',
    ).readAsStringSync();
    expect(survival, isNot(contains('survival-v2-swipe-pending')));
    expect(survival, isNot(contains('AnimatedSwitcher(')));
    expect(survival, isNot(contains('protectHorizontalInput: true')));
    expect('WritingEditorPane('.allMatches(survival), hasLength(1));
    final pane = File(
      'lib/core/editor/presentation/writing_editor_pane.dart',
    ).readAsStringSync();
    expect(pane, contains('hasSelection'));
    expect(pane, isNot(contains('protectHorizontalInput')));
    expect(survival, contains('_seekKey'));
  });
}
