import 'package:drift/drift.dart';
import '../../../core/database/hajnal_database.dart';
import '../application/history_deletion_coordinator.dart';
import '../application/history_store.dart';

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
    final count = switch (event.type) {
      HistoryEventType.note when event.noteId != null => await (_db.delete(
        _db.survivalNotes,
      )..where((n) => n.id.equals(event.noteId!))).go(),
      HistoryEventType.reflection when event.reflectionId != null =>
        await (_db.delete(
          _db.dailyReflections,
        )..where((r) => r.id.equals(event.reflectionId!))).go(),
      _ => throw StateError('Ez az esemény nem törölhető.'),
    };
    if (count != 1) throw StateError('Az esemény már nem található.');
  });

  @override
  Future<void> deletePeriod(int periodId) => _db.transaction(() async {
    final period =
        await (_db.select(_db.recoveryPeriods)
              ..where((p) => p.id.equals(periodId) & p.closedAtUtc.isNotNull()))
            .getSingleOrNull();
    if (period == null) throw StateError('A lezárt időszak már nem található.');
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
    await (_db.delete(
      _db.survivalNotes,
    )..where((n) => n.periodId.equals(periodId))).go();
    await (_db.delete(
      _db.recoveryPeriods,
    )..where((p) => p.id.equals(periodId) & p.closedAtUtc.isNotNull())).go();
  });
}
