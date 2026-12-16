import 'package:drift/drift.dart';
import '../../../core/database/hajnal_database.dart';
import '../application/practice_entry_store.dart';
import '../application/reflection_store.dart' show ReflectionPracticeAnswer;
import '../../../core/editor/application/writing_title.dart';

class PracticeEntryRepository implements PracticeEntryStore {
  PracticeEntryRepository(this._db);
  final HajnalDatabase _db;
  static PracticeEntry entry(PracticeEntryData row) => PracticeEntry(
    id: row.id,
    periodId: row.periodId,
    date: DateTime.parse(row.localDate),
    cardId: row.cardId,
    snapshotTitle: row.cardTitle,
    cardText: row.cardText,
    answer: row.answer,
    note: row.note,
    noteDocument: row.noteDocument,
    title: row.title,
    completed: row.completed,
  );
  Future<void> saveWizardDraft(
    int periodId,
    String localDate,
    ReflectionPracticeAnswer answer,
  ) async {
    // The existing child table is the wizard's private draft cache only.
    // Published history is independently owned by practice_entries.
    await _db
        .into(_db.reflectionPracticeAnswers)
        .insertOnConflictUpdate(
          ReflectionPracticeAnswersCompanion.insert(
            reflectionId: answer.reflectionId,
            cardId: answer.cardId,
            title: Value(answer.snapshotTitle),
            cardText: answer.cardText,
            observation: Value(answer.observation),
            note: Value(answer.note),
            noteDocument: Value(answer.noteDocument),
          ),
        );

    final old =
        await (_db.select(_db.practiceEntries)..where(
              (p) =>
                  p.periodId.equals(periodId) &
                  p.localDate.equals(localDate) &
                  p.cardId.equals(answer.cardId),
            ))
            .getSingleOrNull();
    final values = PracticeEntriesCompanion(
      answer: Value(answer.observation),
      note: Value(answer.observation == 'not_applied' ? '' : answer.note),
      noteDocument: Value(
        answer.observation == 'not_applied' ? null : answer.noteDocument,
      ),
      title: Value(normalizedWritingTitle(answer.ownTitle)),
    );
    if (old == null) {
      await _db
          .into(_db.practiceEntries)
          .insert(
            PracticeEntriesCompanion.insert(
              periodId: periodId,
              localDate: localDate,
              cardId: Value(answer.cardId),
              cardTitle: Value(answer.snapshotTitle),
              cardText: answer.cardText,
              answer: values.answer,
              note: values.note,
              noteDocument: values.noteDocument,
              title: values.title,
            ),
          );
    } else {
      await (_db.update(
        _db.practiceEntries,
      )..where((p) => p.id.equals(old.id))).write(values);
    }
  }

  Future<void> publishSelected(
    int periodId,
    String localDate,
    int? cardId,
  ) async {
    if (cardId == null) {
      return;
    }
    await _db.customUpdate(
      "UPDATE practice_entries SET completed=1,note=CASE WHEN answer='not_applied' THEN '' ELSE note END,note_document=CASE WHEN answer='not_applied' THEN NULL ELSE note_document END WHERE period_id=? AND local_date=? AND card_id=? AND answer IS NOT NULL",
      variables: [Variable(periodId), Variable(localDate), Variable(cardId)],
      updates: {_db.practiceEntries},
      updateKind: UpdateKind.update,
    );
  }

  @override
  Future<PracticeEntry> openById(int id) async => entry(
    await (_db.select(
      _db.practiceEntries,
    )..where((p) => p.id.equals(id))).getSingle(),
  );
  Future<void> _write(PracticeEntry value, {required bool publish}) async {
    final original = await (_db.select(
      _db.practiceEntries,
    )..where((p) => p.id.equals(value.id))).getSingle();
    final hasContent = original.answer != null || value.note.trim().isNotEmpty;
    final count =
        await (_db.update(
          _db.practiceEntries,
        )..where((p) => p.id.equals(value.id))).write(
          PracticeEntriesCompanion(
            // Identity, period/day and source snapshot are immutable after creation.
            title: Value(normalizedWritingTitle(value.title)),
            note: Value(original.answer == 'not_applied' ? '' : value.note),
            noteDocument: Value(
              original.answer == 'not_applied' ? null : value.noteDocument,
            ),
            completed: Value((original.completed || publish) && hasContent),
          ),
        );
    if (count != 1) {
      throw StateError('A gyakorlatbejegyzés már nem található.');
    }
  }

  @override
  Future<void> saveDraft(PracticeEntry entry) => _write(entry, publish: false);
  @override
  Future<void> save(PracticeEntry entry) => _write(entry, publish: true);
  @override
  Future<void> rename(int id, String title) async {
    final count =
        await (_db.update(
          _db.practiceEntries,
        )..where((p) => p.id.equals(id))).write(
          PracticeEntriesCompanion(title: Value(normalizedWritingTitle(title))),
        );
    if (count != 1) {
      throw StateError('A gyakorlatbejegyzés már nem található.');
    }
  }

  Future<void> _forgetDraft(PracticeEntryData entry) async {
    // Unknown legacy source IDs are never inferred from today's card.
    if (entry.cardId == null) {
      return;
    }
    await _db.customUpdate(
      'DELETE FROM reflection_practice_answers WHERE card_id=? AND reflection_id IN (SELECT id FROM daily_reflections WHERE period_id=? AND local_date=?)',
      variables: [
        Variable(entry.cardId!),
        Variable(entry.periodId),
        Variable(entry.localDate),
      ],
      updates: {_db.reflectionPracticeAnswers},
      updateKind: UpdateKind.delete,
    );
  }

  @override
  Future<void> delete(int id) => _db.transaction(() async {
    final entry = await (_db.select(
      _db.practiceEntries,
    )..where((p) => p.id.equals(id))).getSingleOrNull();
    if (entry == null) {
      throw StateError('A gyakorlatbejegyzés már nem található.');
    }
    await _forgetDraft(entry);
    await (_db.delete(_db.practiceEntries)..where((p) => p.id.equals(id))).go();
  });
  Future<void> deleteForPeriod(int periodId) => _db.transaction(() async {
    for (final entry in await (_db.select(
      _db.practiceEntries,
    )..where((p) => p.periodId.equals(periodId))).get()) {
      await _forgetDraft(entry);
    }
    await (_db.delete(
      _db.practiceEntries,
    )..where((p) => p.periodId.equals(periodId))).go();
  });
}
