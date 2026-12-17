import '../domain/practice_answer_rules.dart';
import 'package:drift/drift.dart';
import '../../../core/database/hajnal_database.dart';
import '../../../core/database/daily_entry_slots.dart';
import '../application/practice_entry_store.dart';
import '../application/reflection_store.dart' show ReflectionPracticeAnswer;
import '../../../core/editor/application/writing_title.dart';
import '../../../core/editor/application/daily_entry_conflict.dart';

class PracticeEntryRepository implements PracticeEntryStore {
  PracticeEntryRepository(this._db);
  final HajnalDatabase _db;
  static const dailyCardConflict =
      'Erre a napra már van mentett gyakorlat. A korábbi bejegyzést szerkesztheted; a másik kártya piszkozata megmarad.';

  Future<PracticeEntryData?> publishedForDay(String localDate) async {
    final id = await dailyEntryOwnerId(_db, DailyEntryKind.practice, localDate);
    return id == null
        ? null
        : (_db.select(
            _db.practiceEntries,
          )..where((entry) => entry.id.equals(id))).getSingle();
  }

  Future<void> checkDailyCard(String localDate, int cardId) async {
    final owner = await publishedForDay(localDate);
    if (owner != null && owner.cardId != cardId) {
      throw DailyEntryConflict(dailyCardConflict);
    }
  }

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
  ) => _db.transaction(() async {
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

    final published = await publishedForDay(localDate);
    final local =
        await (_db.select(_db.practiceEntries)..where(
              (p) =>
                  p.periodId.equals(periodId) &
                  p.localDate.equals(localDate) &
                  p.cardId.equals(answer.cardId),
            ))
            .getSingleOrNull();
    if (published != null &&
        published.cardId != answer.cardId &&
        local?.completed == true) {
      throw DailyEntryConflict(dailyCardConflict);
    }
    final old = published?.cardId == answer.cardId ? published : local;
    final values = PracticeEntriesCompanion(
      answer: Value(answer.observation),
      note: Value(answer.observation == 'not_applied' ? '' : answer.note),
      noteDocument: Value(
        answer.observation == 'not_applied' ? null : answer.noteDocument,
      ),
      title: Value(normalizedWritingTitle(answer.ownTitle)),
    );
    if (old != null &&
        old.completed &&
        !practiceAnswerCompletionAllowed(answer.observation, answer.note)) {
      // The private wizard cache retains this candidate; history keeps its valid body.
      await (_db.update(_db.practiceEntries)..where((p) => p.id.equals(old.id)))
          .write(PracticeEntriesCompanion(title: values.title));
      return;
    }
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
  });

  Future<void> publishSelected(
    int periodId,
    String localDate,
    int? cardId, {
    required int reflectionId,
  }) => _db.transaction(() async {
    if (cardId == null) {
      return;
    }
    final published = await publishedForDay(localDate);
    if (published != null && published.cardId != cardId) {
      throw DailyEntryConflict(dailyCardConflict);
    }
    final draft =
        await (_db.select(_db.reflectionPracticeAnswers)..where(
              (answer) =>
                  answer.reflectionId.equals(reflectionId) &
                  answer.cardId.equals(cardId),
            ))
            .getSingleOrNull();
    if (draft != null &&
        !practiceAnswerCompletionAllowed(draft.observation, draft.note)) {
      throw const PracticeAnswerRequired();
    }
    if (published != null) {
      if (!practiceAnswerCompletionAllowed(published.answer, published.note)) {
        throw const PracticeAnswerRequired();
      }
      return;
    }
    final selected =
        await (_db.select(_db.practiceEntries)..where(
              (entry) =>
                  entry.periodId.equals(periodId) &
                  entry.localDate.equals(localDate) &
                  entry.cardId.equals(cardId) &
                  entry.answer.isNotNull(),
            ))
            .getSingleOrNull();
    if (selected == null) return;
    if (!practiceAnswerCompletionAllowed(selected.answer, selected.note)) {
      throw const PracticeAnswerRequired();
    }
    await (_db.update(
      _db.practiceEntries,
    )..where((entry) => entry.id.equals(selected.id))).write(
      PracticeEntriesCompanion(
        completed: const Value(true),
        note: Value(selected.answer == 'not_applied' ? '' : selected.note),
        noteDocument: Value(
          selected.answer == 'not_applied' ? null : selected.noteDocument,
        ),
      ),
    );
  });

  @override
  Future<PracticeEntry> openById(int id) async => entry(
    await (_db.select(
      _db.practiceEntries,
    )..where((p) => p.id.equals(id))).getSingle(),
  );
  Future<void> _write(
    PracticeEntry value, {
    required bool publish,
  }) => _db.transaction(() async {
    final original = await (_db.select(
      _db.practiceEntries,
    )..where((p) => p.id.equals(value.id))).getSingle();
    final completionAllowed = practiceAnswerCompletionAllowed(
      original.answer,
      value.note,
    );
    if (publish && !completionAllowed) {
      throw const PracticeAnswerRequired();
    }
    final preservePublishedBody = original.completed && !completionAllowed;
    final hasContent = original.answer != null || value.note.trim().isNotEmpty;
    if (publish && !original.completed && hasContent) {
      final owner = await publishedForDay(original.localDate);
      if (owner != null && owner.id != original.id) {
        throw DailyEntryConflict(dailyCardConflict);
      }
    }
    final count =
        await (_db.update(
          _db.practiceEntries,
        )..where((p) => p.id.equals(value.id))).write(
          PracticeEntriesCompanion(
            // Identity, period/day and source snapshot are immutable after creation.
            title: Value(normalizedWritingTitle(value.title)),
            note: preservePublishedBody
                ? const Value.absent()
                : Value(original.answer == 'not_applied' ? '' : value.note),
            noteDocument: preservePublishedBody
                ? const Value.absent()
                : Value(
                    original.answer == 'not_applied'
                        ? null
                        : value.noteDocument,
                  ),
            completed: Value((original.completed || publish) && hasContent),
          ),
        );
    if (count != 1) {
      throw StateError('A gyakorlatbejegyzés már nem található.');
    }
  });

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
      'DELETE FROM reflection_practice_answers WHERE card_id=? AND reflection_id IN '
      '(SELECT r.id FROM daily_reflections r WHERE r.local_date=? AND NOT EXISTS '
      '(SELECT 1 FROM practice_entries other WHERE other.local_date=r.local_date '
      'AND other.period_id=r.period_id AND other.card_id=? AND other.id<>?))',
      variables: [
        Variable(entry.cardId!),
        Variable(entry.localDate),
        Variable(entry.cardId!),
        Variable(entry.id),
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
