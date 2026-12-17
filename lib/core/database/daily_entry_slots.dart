import 'package:drift/drift.dart';
import 'hajnal_database.dart';

enum DailyEntryKind {
  reflection('daily_reflections', 'completed'),
  practice('practice_entries', 'completed'),
  panic('survival_notes', 'published');

  const DailyEntryKind(this.table, this.publication);
  final String table, publication;
}

/// Call inside the writer's transaction. Old duplicates stay separate; a new
/// daily entry resumes the oldest published owner before considering drafts.
Future<int?> dailyEntryOwnerId(
  HajnalDatabase db,
  DailyEntryKind kind,
  String localDate, {
  bool includeDrafts = false,
}) async {
  final row = await db
      .customSelect(
        'SELECT id FROM ${kind.table} WHERE local_date=? '
        '${includeDrafts ? '' : 'AND ${kind.publication}=1 '} '
        'ORDER BY ${kind.publication} DESC,id LIMIT 1',
        variables: [Variable(localDate)],
      )
      .getSingleOrNull();
  return row?.read<int>('id');
}
