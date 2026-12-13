import 'dart:convert';
import 'package:drift/drift.dart';
import '../../../core/database/hajnal_database.dart';
import '../../practice/application/practice_store.dart';
import '../../recovery/domain/calendar.dart';
import '../application/reflection_store.dart';

class ReflectionRepository implements ReflectionStore {
  ReflectionRepository(this._db, this._practice);
  final HajnalDatabase _db;
  final PracticeStore _practice;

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
  Future<ReflectionEntry> open(
    int periodId,
    DateTime date,
  ) => _db.transaction(() async {
    final now = DateTime.now();
    final day = validatedStartDate(date, now);
    final query = _db.select(_db.dailyReflections)
      ..where((r) => r.periodId.equals(periodId) & r.localDate.equals(day));
    var row = await query.getSingleOrNull();
    if (row == null) {
      final active =
          await (_db.select(_db.recoveryPeriods)
                ..where((p) => p.id.equals(periodId) & p.closedAtUtc.isNull()))
              .getSingleOrNull();
      if (active == null) throw StateError('Az aktív időszak megváltozott.');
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
    if (row.localDate != validatedStartDate(now, now)) return false;
    return await (_db.select(
              _db.recoveryPeriods,
            )..where((p) => p.id.equals(row.periodId) & p.closedAtUtc.isNull()))
            .getSingleOrNull() !=
        null;
  }

  ReflectionPracticeAnswer _answer(ReflectionPracticeAnswerData row) =>
      ReflectionPracticeAnswer(
        reflectionId: row.reflectionId,
        cardId: row.cardId,
        cardText: row.cardText,
        title: row.title,
        observation: row.observation,
        note: row.note,
        noteDocument: row.noteDocument,
      );

  Future<List<ReflectionPracticeAnswer>> _answers(int id) async =>
      List.unmodifiable(
        (await (_db.select(_db.reflectionPracticeAnswers)
                  ..where((a) => a.reflectionId.equals(id))
                  ..orderBy([(a) => OrderingTerm.asc(a.cardId)]))
                .get())
            .map(_answer),
      );

  Future<ReflectionPracticeView> _practiceView(DailyReflection row) async {
    final answers = await _answers(row.id);
    if (!await _isLive(row)) {
      return ReflectionPracticeView(live: false, answers: answers);
    }
    final active = (await _practice.watch().first).where(
      (card) => card.status == 'active',
    );
    return ReflectionPracticeView(
      live: true,
      answers: answers,
      activeCard: active.isEmpty ? null : active.single,
    );
  }

  @override
  Future<ReflectionPracticeView> loadPractice(int reflectionId) async {
    final row = await (_db.select(
      _db.dailyReflections,
    )..where((r) => r.id.equals(reflectionId))).getSingle();
    return _practiceView(row);
  }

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
    // Use the immutable card seen at input time; activation/deletion cannot rebind it.
    await _db
        .into(_db.reflectionPracticeAnswers)
        .insertOnConflictUpdate(
          ReflectionPracticeAnswersCompanion.insert(
            reflectionId: reflectionId,
            cardId: answer.cardId,
            title: Value(answer.title),
            cardText: answer.cardText,
            observation: Value(answer.observation),
            note: Value(answer.note),
            noteDocument: Value(answer.noteDocument),
          ),
        );
  });

  Future<void> _write(
    ReflectionEntry entry,
    bool complete, {
    bool hasVoice = false,
    bool hasPractice = false,
  }) async {
    final count =
        await (_db.update(_db.dailyReflections)..where(
              (r) =>
                  r.id.equals(entry.id) & r.completed.equals(entry.completed),
            ))
            .write(
              DailyReflectionsCompanion(
                mood: Value(entry.mood),
                prompt: Value(entry.prompt),
                title: Value(entry.title),
                body: Value(entry.text),
                bodyDocument: Value(entry.textDocument),
                noteDocument: Value(entry.noteDocument),
                observation: Value(entry.observation),
                note: Value(entry.note),
                completed: Value(
                  entry.completed ||
                      (complete &&
                          (entry.hasContent || hasVoice || hasPractice)),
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
    await _write(
      entry,
      true,
      hasVoice: ready.isNotEmpty,
      hasPractice: (await _answers(entry.id)).any((a) => a.hasContent),
    );
  });

  Future<bool> afterVoiceDeletion(int reflectionId) async {
    final row = await (_db.select(
      _db.dailyReflections,
    )..where((r) => r.id.equals(reflectionId))).getSingle();
    if (!row.completed ||
        _entry(row).hasContent ||
        (await _answers(reflectionId)).any((a) => a.hasContent)) {
      return row.completed;
    }
    final remaining =
        await (_db.select(_db.voiceMemos)..where(
              (m) =>
                  m.reflectionId.equals(reflectionId) & m.state.equals('ready'),
            ))
            .get();
    if (remaining.isNotEmpty) return true;
    await (_db.update(_db.dailyReflections)
          ..where((r) => r.id.equals(reflectionId)))
        .write(const DailyReflectionsCompanion(completed: Value(false)));
    return false;
  }
}
