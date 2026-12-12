import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/history/application/history_store.dart';
import 'package:hajnal/features/history/application/history_timeline_rows.dart';

void main() {
  test(
    'local calendar groups keep the exact order identities markers and year boundaries',
    () {
      final events = [
        HistoryEvent(HistoryEventType.start, DateTime(2024), 'start'),
        HistoryEvent(
          HistoryEventType.note,
          DateTime(2024, 1, 1, 8),
          'first',
          noteId: 7,
        ),
        HistoryEvent(
          HistoryEventType.reflection,
          DateTime(2024),
          'second',
          reflectionId: 7,
        ),
        HistoryEvent(HistoryEventType.note, DateTime(2025), 'third', noteId: 8),
        HistoryEvent(HistoryEventType.close, DateTime(2025, 2), 'close'),
      ];
      final index = HistoryTimelineRows(events);
      expect(index.months, [DateTime(2024), DateTime(2025), DateTime(2025, 2)]);
      expect(index.years, [2024, 2025]);
      expect(
        index.rows.where((row) => row.event != null).map((row) => row.event),
        orderedEquals(events),
      );
      expect(
        index.rows
            .where((row) => row.kind == HistoryTimelineRowKind.day)
            .length,
        3,
      );
      expect(
        index.rows.map((row) => row.key).toSet().length,
        index.rows.length,
      );
      for (final month in index.months) {
        final first = index.rows[index.monthStarts[month]!];
        expect(first.kind, HistoryTimelineRowKind.month);
        expect(first.month, month);
      }
      expect(
        index.rows.where((r) => r.event != null && r.firstInDay).length,
        3,
      );
      final filtered = HistoryTimelineRows([events[3]]);
      expect(filtered.monthStarts.keys, [DateTime(2025)]);
      expect(HistoryTimelineRows([]).rows, isEmpty);
    },
  );
}
