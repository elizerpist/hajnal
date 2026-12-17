import 'package:drift/drift.dart';
import '../../../core/database/hajnal_database.dart';
import '../application/history_deletion_coordinator.dart';
import '../application/history_store.dart';
import 'history_event_owner.dart';
import '../../panic/data/panic_repository.dart';
import '../../reflection/data/practice_entry_repository.dart';

class HistoryDeletionRepository implements HistoryDeletionStore {
  HistoryDeletionRepository(
    this._db, {
    required this.resolveDueMemoriesForPeriod,
    required this.deleteDiscussedForPeriod,
  });
  final HajnalDatabase _db;
  final Future<void> Function(int) resolveDueMemoriesForPeriod;
  final Future<void> Function(int) deleteDiscussedForPeriod;

  @override
  Future<void> deleteEvent(HistoryEvent event) => _db.transaction(() async {
    await verifyHistoryEventOwner(_db, event);
    final count = switch (event.type) {
      HistoryEventType.note when event.noteId != null => await (_db.delete(
        _db.survivalNotes,
      )..where((n) => n.id.equals(event.noteId!))).go(),
      HistoryEventType.practice when event.practiceEntryId != null =>
        await _deletePractice(event.practiceEntryId!),
      HistoryEventType.reflection when event.reflectionId != null =>
        await (_db.delete(
          _db.dailyReflections,
        )..where((r) => r.id.equals(event.reflectionId!))).go(),
      _ => throw StateError('Ez az esemény nem törölhető.'),
    };
    if (count != 1) {
      throw StateError('Az esemény már nem található.');
    }
    if (event.type == HistoryEventType.note) {
      await _forgetNotes({event.noteId!});
    }
  });

  @override
  Future<void> deletePeriod(int periodId) => _db.transaction(() async {
    final period =
        await (_db.select(_db.recoveryPeriods)
              ..where((p) => p.id.equals(periodId) & p.closedAtUtc.isNotNull()))
            .getSingleOrNull();
    if (period == null) {
      throw StateError('A lezárt időszak már nem található.');
    }
    await resolveDueMemoriesForPeriod(periodId);
    await deleteDiscussedForPeriod(periodId);
    await (_db.delete(
      _db.meetingAttendances,
    )..where((a) => a.periodId.equals(periodId))).go();
    await (_db.delete(
      _db.meetingMemories,
    )..where((m) => m.periodId.equals(periodId))).go();
    await (_db.delete(
      _db.dailyReflections,
    )..where((r) => r.periodId.equals(periodId))).go();
    await PracticeEntryRepository(_db).deleteForPeriod(periodId);
    final notes = await (_db.select(
      _db.survivalNotes,
    )..where((n) => n.periodId.equals(periodId))).get();
    await (_db.delete(
      _db.survivalNotes,
    )..where((n) => n.periodId.equals(periodId))).go();
    await _forgetNotes(notes.map((note) => note.id).toSet());
    await (_db.delete(
      _db.recoveryPeriods,
    )..where((p) => p.id.equals(periodId) & p.closedAtUtc.isNotNull())).go();
  });

  Future<int> _deletePractice(int id) async {
    await PracticeEntryRepository(_db).delete(id);
    return 1;
  }

  Future<void> _forgetNotes(Set<int> ids) =>
      PanicRepository(_db).forgetDeletedNotes(ids);
}
