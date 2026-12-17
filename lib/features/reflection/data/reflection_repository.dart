import 'dart:convert';
import 'package:drift/drift.dart';
import '../domain/practice_answer_rules.dart';
import '../../../core/database/hajnal_database.dart';
import '../../../core/database/daily_entry_slots.dart';
import '../../practice/application/practice_store.dart';
import '../../recovery/domain/calendar.dart';
import '../application/reflection_store.dart';
import 'practice_entry_repository.dart';
import '../../../core/editor/application/writing_title.dart';
import '../../../core/editor/application/daily_entry_conflict.dart';

class ReflectionRepository
    implements
        ReflectionStore,
        ReflectionPracticeSelectionStore,
        ReflectionWritingStore,
        ReflectionPracticeEntryProvider {
  ReflectionRepository(this._db, this._practice);
  final HajnalDatabase _db;
  final PracticeStore _practice;
  @override
  PracticeEntryStore get practiceEntries => PracticeEntryRepository(_db);

  ReflectionEntry _entry(DailyReflection row) => ReflectionEntry(
    id: row.id,
    periodId: row.periodId,
    date: DateTime.parse(row.localDate),
    mood: row.mood,
    prompt: row.prompt,
    title: row.title,
    text: row.body,
    textDocument: row.bodyDocument,
    noteDocument: row.noteDocument,
    snapshot: row.practiceSnapshot == null
        ? null
        : PracticeSnapshot.fromJson(
            Map<String, Object?>.from(jsonDecode(row.practiceSnapshot!) as Map),
          ),
    observation: row.observation,
    note: row.note,
    completed: row.completed,
  );

  @override
  Stream<bool> watchEnabled() =>
      (_db.select(_db.recoveryPeriods)..where((p) => p.closedAtUtc.isNull()))
          .watchSingleOrNull()
          .map((period) => period != null);

  @override
  Future<ReflectionEntry> open(int periodId, DateTime date) =>
      _db.transaction(() async {
        final now = DateTime.now();
        final day = validatedStartDate(date, now);
        final ownerId = await dailyEntryOwnerId(
          _db,
          DailyEntryKind.reflection,
          day,
          includeDrafts: true,
        );
        var row = ownerId == null
            ? null
            : await (_db.select(
                _db.dailyReflections,
              )..where((r) => r.id.equals(ownerId))).getSingle();
        if (row == null) {
          final active =
              await (_db.select(_db.recoveryPeriods)..where(
                    (p) => p.id.equals(periodId) & p.closedAtUtc.isNull(),
                  ))
                  .getSingleOrNull();
          if (active == null) {
            throw StateError('Az aktív időszak megváltozott.');
          }
          final id = await _db
              .into(_db.dailyReflections)
              .insert(
                DailyReflectionsCompanion.insert(
                  periodId: periodId,
                  localDate: day,
                ),
              );
          row = await (_db.select(
            _db.dailyReflections,
          )..where((r) => r.id.equals(id))).getSingle();
        }
        return _entry(row);
      });

  @override
  Future<ReflectionEntry> openById(int id) async => _entry(
    await (_db.select(
      _db.dailyReflections,
    )..where((r) => r.id.equals(id))).getSingle(),
  );

  Future<bool> _isLive(DailyReflection row) async {
    final now = DateTime.now();
    if (row.localDate != validatedStartDate(now, now)) {
      return false;
    }
    return true;
  }

  ReflectionPracticeAnswer _answer(int reflectionId, PracticeEntryData row) =>
      ReflectionPracticeAnswer(
        reflectionId: reflectionId,
        entryId: row.id,
        cardId: row.cardId!,
        title: row.cardTitle,
        cardText: row.cardText,
        ownTitle: row.title,
        observation: row.answer,
        note: row.note,
        noteDocument: row.noteDocument,
      );

  Future<List<PracticeEntryData>> _entries(DailyReflection row) =>
      (_db.select(_db.practiceEntries)
            ..where(
              (p) =>
                  p.periodId.equals(row.periodId) &
                  p.localDate.equals(row.localDate),
            )
            ..orderBy([(p) => OrderingTerm.asc(p.id)]))
          .get();

  Future<ReflectionPracticeView> _practiceView(DailyReflection row) async {
    final live = await _isLive(row);
    final published = live
        ? await PracticeEntryRepository(_db).publishedForDay(row.localDate)
        : null;
    final drafts = await (_db.select(
      _db.reflectionPracticeAnswers,
    )..where((a) => a.reflectionId.equals(row.id))).get();
    final entries = await _entries(row);
    final selectedByCard = <int, PracticeEntryData>{};
    for (final entry in entries) {
      if (entry.cardId != null) {
        selectedByCard.putIfAbsent(entry.cardId!, () => entry);
      }
    }
    if (published != null && published.cardId != null) {
      selectedByCard[published.cardId!] = published;
    }
    final answers = selectedByCard.values.map((p) {
      var answer = _answer(row.id, p);
      final hasOtherLocalOwner = entries.any(
        (entry) => entry.cardId == p.cardId && entry.id != p.id,
      );
      if (p.answer == 'not_applied' && !hasOtherLocalOwner) {
        final positiveDraft = drafts.where((a) => a.cardId == p.cardId);
        if (positiveDraft.isNotEmpty) {
          answer = answer.copyWith(
            note: positiveDraft.single.note,
            noteDocument: positiveDraft.single.noteDocument,
          );
        }
      }
      if (live && !hasOtherLocalOwner) {
        final candidate = drafts.where((a) => a.cardId == p.cardId);
        if (candidate.isNotEmpty &&
            !practiceAnswerCompletionAllowed(
              candidate.single.observation,
              candidate.single.note,
            )) {
          answer = answer.copyWith(
            observation: candidate.single.observation,
            note: candidate.single.note,
            noteDocument: candidate.single.noteDocument,
          );
        }
      }
      return answer;
    }).toList();
    final cards = live ? await _practice.watch().first : <PracticeCard>[];
    final active = cards.where((c) => c.status == 'active');
    final selected = published?.cardId ?? row.practiceSelectedCardId;
    return ReflectionPracticeView(
      live: live,
      answers: List.unmodifiable(answers),
      activeCard: active.isEmpty ? null : active.single,
      selectedCardId: selected,
      cards: List.unmodifiable(cards),
    );
  }

  @override
  Future<ReflectionPracticeView> loadPractice(int reflectionId) async =>
      _practiceView(
        await (_db.select(
          _db.dailyReflections,
        )..where((r) => r.id.equals(reflectionId))).getSingle(),
      );

  @override
  Future<void> selectPractice(int reflectionId, PracticeCard card) =>
      _db.transaction(() async {
        final row = await (_db.select(
          _db.dailyReflections,
        )..where((r) => r.id.equals(reflectionId))).getSingle();
        if (!await _isLive(row)) {
          throw StateError('Ez a reflexió már történeti bejegyzés.');
        }
        final available = await _practice.watch().first;
        if (!available.any((c) => c.id == card.id)) {
          throw StateError('A gyakorlat már nem érhető el.');
        }
        await PracticeEntryRepository(
          _db,
        ).checkDailyCard(row.localDate, card.id);
        await (_db.update(
          _db.dailyReflections,
        )..where((r) => r.id.equals(reflectionId))).write(
          DailyReflectionsCompanion(practiceSelectedCardId: Value(card.id)),
        );
      });

  @override
  Future<void> savePracticeAnswer(
    int reflectionId,
    ReflectionPracticeAnswer answer,
  ) => _db.transaction(() async {
    if (answer.reflectionId != reflectionId ||
        answer.cardId <= 0 ||
        answer.cardText.trim().isEmpty) {
      throw ArgumentError('Érvénytelen gyakorlatválasz.');
    }
    final row = await (_db.select(
      _db.dailyReflections,
    )..where((r) => r.id.equals(reflectionId))).getSingle();
    if (!await _isLive(row)) {
      throw StateError('Ez a reflexió már történeti bejegyzés.');
    }
    await PracticeEntryRepository(
      _db,
    ).saveWizardDraft(row.periodId, row.localDate, answer);
  });

  Future<void> _write(
    ReflectionEntry entry,
    bool complete, {
    bool hasVoice = false,
  }) async {
    final existing = await (_db.select(
      _db.dailyReflections,
    )..where((r) => r.id.equals(entry.id))).getSingle();
    if (complete && !existing.completed && (entry.hasContent || hasVoice)) {
      final ownerId = await dailyEntryOwnerId(
        _db,
        DailyEntryKind.reflection,
        existing.localDate,
      );
      if (ownerId != null && ownerId != entry.id) {
        throw DailyEntryConflict(
          'Erre a napra már van napi reflexió. A meglévő bejegyzést nyisd meg a folytatáshoz.',
        );
      }
    }
    final count =
        await (_db.update(_db.dailyReflections)..where(
              (r) =>
                  r.id.equals(entry.id) &
                  r.periodId.equals(entry.periodId) &
                  r.completed.equals(
                    complete ? existing.completed : entry.completed,
                  ) &
                  r.localDate.equals(
                    validatedStartDate(entry.date, entry.date),
                  ),
            ))
            .write(
              DailyReflectionsCompanion(
                mood: Value(entry.mood),
                prompt: Value(entry.prompt),
                title: Value(normalizedWritingTitle(entry.title)),
                body: Value(entry.text),
                bodyDocument: Value(entry.textDocument),
                noteDocument: Value(entry.noteDocument),
                observation: Value(entry.observation),
                note: Value(entry.note),
                completed: Value(
                  complete
                      ? (entry.hasContent || hasVoice)
                      : existing.completed,
                ),
              ),
            );
    if (count != 1) {
      throw StateError(
        'A reflexió időközben megváltozott vagy már nem található.',
      );
    }
  }

  @override
  Future<void> saveDraft(ReflectionEntry entry) => _write(entry, false);
  @override
  Future<void> finish(ReflectionEntry entry) => _db.transaction(() async {
    final ready =
        await (_db.select(_db.voiceMemos)..where(
              (m) => m.reflectionId.equals(entry.id) & m.state.equals('ready'),
            ))
            .get();
    await _write(entry, true, hasVoice: ready.isNotEmpty);
    // Both independent outputs become visible in the same SQLite transaction.
    // Drafts without an explicit answer are not published by completing the wizard.
    final persisted = await (_db.select(
      _db.dailyReflections,
    )..where((r) => r.id.equals(entry.id))).getSingle();
    await PracticeEntryRepository(_db).publishSelected(
      entry.periodId,
      persisted.localDate,
      persisted.practiceSelectedCardId,
      reflectionId: entry.id,
    );
  });

  static Future<void> renameTitle(
    HajnalDatabase db,
    int id,
    String title,
  ) async {
    final count =
        await (db.update(
          db.dailyReflections,
        )..where((r) => r.id.equals(id))).write(
          DailyReflectionsCompanion(
            title: Value(normalizedWritingTitle(title)),
          ),
        );
    if (count != 1) {
      throw StateError('A reflexió már nem található.');
    }
  }

  @override
  Future<void> saveWriting(ReflectionEntry entry) => _db.transaction(() async {
    final ready =
        await (_db.select(_db.voiceMemos)..where(
              (m) => m.reflectionId.equals(entry.id) & m.state.equals('ready'),
            ))
            .get();
    await _write(entry, true, hasVoice: ready.isNotEmpty);
  });

  Future<bool> afterVoiceDeletion(int reflectionId) async {
    final row = await (_db.select(
      _db.dailyReflections,
    )..where((r) => r.id.equals(reflectionId))).getSingle();
    if (!row.completed || _entry(row).hasContent) {
      return row.completed;
    }
    final remaining =
        await (_db.select(_db.voiceMemos)..where(
              (m) =>
                  m.reflectionId.equals(reflectionId) & m.state.equals('ready'),
            ))
            .get();
    if (remaining.isNotEmpty) {
      return true;
    }
    await (_db.update(_db.dailyReflections)
          ..where((r) => r.id.equals(reflectionId)))
        .write(const DailyReflectionsCompanion(completed: Value(false)));
    return false;
  }
}
