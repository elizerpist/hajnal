import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'month navigation keeps one lazy viewport and the shared menu surface',
    () {
      final timeline = File(
        'lib/features/history/presentation/history_timeline.dart',
      ).readAsStringSync();
      final rail = File(
        'lib/features/history/presentation/history_month_index.dart',
      ).readAsStringSync();
      expect(timeline, contains('ScrollablePositionedList.builder('));
      expect(timeline, contains('HajnalContextMenu<int>('));
      expect(timeline, contains('hajnalContextMenuItem('));
      expect(timeline, contains('Icons.keyboard_arrow_down'));
      expect(timeline, contains('PopupMenuDivider(height: 1)'));
      expect(
        timeline,
        isNot(contains('bottom: indexed ? constraints.maxHeight')),
      );
      expect(rail, isNot(contains('PopupMenuButton')));
      expect(rail, isNot(contains('Icons.more_vert')));
      expect(rail, isNot(contains('ItemScrollController')));
      for (final source in [timeline, rail]) {
        for (final forbidden in [
          'package:drift/',
          'package:http/',
          '/data/',
          'GlobalKey',
          'ensureVisible',
          'SharedPreferences',
        ]) {
          expect(source, isNot(contains(forbidden)));
        }
      }
    },
  );
}
