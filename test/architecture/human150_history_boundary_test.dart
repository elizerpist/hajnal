import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'history reads module settings and summaries through application ports',
    () {
      for (final entity in Directory(
        'lib/features/history/presentation',
      ).listSync()) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final source = entity.readAsStringSync();
        for (final forbidden in [
          'package:drift/',
          'core/database/',
          '/data/',
          'watchModules(',
        ]) {
          expect(source, isNot(contains(forbidden)), reason: entity.path);
        }
      }
      final controller = File(
        'lib/features/history/application/history_controller.dart',
      ).readAsStringSync();
      expect(controller, contains('HistoryPeriodSummaryReader'));
      expect(controller, contains('Stream<Set<OnboardingModule>>? modules'));
      for (final forbidden in [
        'package:flutter/material.dart',
        'BuildContext',
        '/data/',
        'core/database/',
      ]) {
        expect(controller, isNot(contains(forbidden)));
      }
      final calendar = File(
        'lib/features/history/presentation/history_calendar.dart',
      ).readAsStringSync();
      expect(calendar, contains('CalendarNavigation('));
      expect(calendar, contains('widget.firstDate'));
      expect(calendar, contains('widget.lastDate'));
      expect(calendar, isNot(contains('CalendarMove?')));
      final timeline = File(
        'lib/features/history/presentation/history_timeline.dart',
      ).readAsStringSync();
      expect(timeline, contains('overscroll: false'));
      final page = File(
        'lib/features/history/presentation/history_page.dart',
      ).readAsStringSync();
      expect(page, contains('c.metricTypes'));
      expect(page, contains("Key('history-period-surface')"));
      final meetings = File(
        'lib/features/meetings/data/meeting_repository.dart',
      ).readAsStringSync();
      final preview = meetings.substring(
        meetings.indexOf('Future<Set<int>> periodDeletionOccurrenceIds'),
        meetings.indexOf('Future<List<TypedResult>> _dueMemoryRowsForPeriod'),
      );
      for (final forbidden in [
        '.update(',
        '.delete(',
        '.into(',
        'customStatement(',
      ]) {
        expect(preview, isNot(contains(forbidden)));
      }
      expect(preview, contains('_dueMemoryRowsForPeriod(periodId)'));
      final resolver = meetings.substring(
        meetings.indexOf('Future<void> resolveDueMemoriesForPeriod'),
        meetings.indexOf('Future<void> setAttendance'),
      );
      expect(resolver, contains('_dueMemoryRowsForPeriod(periodId)'));
      expect(resolver, isNot(contains('_periodFromRows(')));
    },
  );
}
