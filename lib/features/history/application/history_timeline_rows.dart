import 'history_store.dart';

String historyEventKey(HistoryEvent event) =>
    'history-event-${event.type.name}-${event.noteId ?? event.reflectionId ?? event.practiceEntryId ?? event.meetingOccurrenceId ?? event.sponsorTopicId ?? event.date.toIso8601String()}';

enum HistoryTimelineRowKind { month, day, event }

class HistoryTimelineRow {
  const HistoryTimelineRow(
    this.kind,
    this.date, {
    this.event,
    this.firstInDay = false,
  });
  final HistoryTimelineRowKind kind;
  final DateTime date;
  final HistoryEvent? event;
  final bool firstInDay;
  DateTime get month => DateTime(date.year, date.month);
  String get key => switch (kind) {
    HistoryTimelineRowKind.month =>
      'history-month-heading-${date.year}-${date.month}',
    HistoryTimelineRowKind.day =>
      'history-day-${date.year}-${date.month}-${date.day}',
    HistoryTimelineRowKind.event => historyEventKey(event!),
  };
}

/// A light presentation index over the controller's already ordered local dates.
class HistoryTimelineRows {
  HistoryTimelineRows(List<HistoryEvent> events) {
    final result = <HistoryTimelineRow>[];
    final starts = <DateTime, int>{};
    final byYear = <int, List<DateTime>>{};
    DateTime? previousDay;
    for (var i = 0; i < events.length; i++) {
      final event = events[i];
      final day = DateTime(event.date.year, event.date.month, event.date.day);
      final month = DateTime(day.year, day.month);
      if (!starts.containsKey(month)) {
        starts[month] = result.length;
        (byYear[month.year] ??= []).add(month);
        result.add(HistoryTimelineRow(HistoryTimelineRowKind.month, month));
      }
      final first = day != previousDay;
      if (first) {
        result.add(HistoryTimelineRow(HistoryTimelineRowKind.day, day));
      }
      result.add(
        HistoryTimelineRow(
          HistoryTimelineRowKind.event,
          day,
          event: event,
          firstInDay: first,
        ),
      );
      previousDay = day;
    }
    rows = List.unmodifiable(result);
    monthStarts = Map.unmodifiable(starts);
    months = List.unmodifiable(starts.keys);
    years = List.unmodifiable(byYear.keys);
    monthsByYear = Map.unmodifiable(
      byYear.map(
        (year, months) => MapEntry(year, List<DateTime>.unmodifiable(months)),
      ),
    );
  }
  late final List<HistoryTimelineRow> rows;
  late final Map<DateTime, int> monthStarts;
  late final List<DateTime> months;
  late final List<int> years;
  late final Map<int, List<DateTime>> monthsByYear;
}
