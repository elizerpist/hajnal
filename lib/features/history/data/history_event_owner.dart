import 'package:drift/drift.dart';
import '../../../core/database/hajnal_database.dart';
import '../application/history_store.dart';

/// The history read model can only mutate its original event-period pair.
Future<void> verifyHistoryEventOwner(
  HajnalDatabase db,
  HistoryEvent event,
) async {
  final periodId = event.periodId;
  if (periodId == null) return;
  final (table, id) = switch (event.type) {
    HistoryEventType.note => ('survival_notes', event.noteId),
    HistoryEventType.reflection => ('daily_reflections', event.reflectionId),
    HistoryEventType.practice => ('practice_entries', event.practiceEntryId),
    _ => throw StateError('Ez az esemény nem szerkeszthető.'),
  };
  if (id == null) throw StateError('Az esemény már nem található.');
  final row = await db
      .customSelect(
        'SELECT id FROM $table WHERE id = ? AND period_id = ?',
        variables: [Variable<int>(id), Variable<int>(periodId)],
      )
      .getSingleOrNull();
  if (row == null) throw StateError('Az esemény időszaka megváltozott.');
}
