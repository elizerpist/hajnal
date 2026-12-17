import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('both calendar adapters reuse one navigation and picker owner', () {
    final core = Directory('lib/core/calendar');
    expect(core.existsSync(), isTrue);
    final domain = File(
      'lib/core/calendar/application/calendar_navigation.dart',
    ).readAsStringSync();
    for (final forbidden in [
      'package:flutter/',
      'dart:io',
      'features/',
      'Repository',
    ]) {
      expect(domain, isNot(contains(forbidden)));
    }
    final navigator = File(
      'lib/core/calendar/presentation/calendar_month_navigator.dart',
    ).readAsStringSync();
    for (final forbidden in [
      'features/',
      'Repository',
      'HistoryEvent',
      'onChanged(date)',
      'EagerGestureRecognizer',
    ]) {
      expect(navigator, isNot(contains(forbidden)));
    }
    final gestures = File(
      'lib/core/calendar/presentation/calendar_gesture_surface.dart',
    ).readAsStringSync();
    expect(gestures, contains('calendarMoveForDrag('));
    expect(gestures, isNot(contains('EagerGestureRecognizer')));
    expect(navigator, contains('CalendarGestureSurface('));
    expect(navigator, contains('AnimatedSize('));
    expect(navigator, contains('GridView.builder('));
    for (final path in [
      'lib/features/onboarding/presentation/onboarding_calendar.dart',
      'lib/features/history/presentation/history_calendar.dart',
    ]) {
      final source = File(path).readAsStringSync();
      expect(source, contains('CalendarMonthNavigator('), reason: path);
      expect(source, isNot(contains('onPanEnd:')), reason: path);
      expect(source, isNot(contains('_selectionPanel(')), reason: path);
      expect(source, isNot(contains('addMonthsToMonthDate')), reason: path);
      for (final forbidden in ['core/database/', 'package:drift/']) {
        expect(source, isNot(contains(forbidden)), reason: path);
      }
    }
  });
}
