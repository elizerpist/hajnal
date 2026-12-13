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
  Future<ReflectionEntry> open(int periodId, DateTime date) =>
      _db.transaction(() async {
        final now = DateTime.now();
        final day = validatedStartDate(date, now);
        final query = _db.select(_db.dailyReflections)
          ..where((r) => r.periodId.equals(periodId) & r.localDate.equals(day));
        var row = await query.getSingleOrNull();
        final today = validatedStartDate(now, now);
        if (row == null ||
            (!row.completed &&
                row.observation == null &&
                row.note.trim().isEmpty &&
                day == today)) {
          final active =
              await (_db.select(_db.recoveryPeriods)..where(
                    (p) => p.id.equals(periodId) & p.closedAtUtc.isNull(),
                  ))
                  .getSingleOrNull();
          if (active == null) {
            if (row == null) throw StateError('Az aktív időszak megváltozott.');
            return _entry(row);
          }
          final cards = await _practice.watch().first;
          final activeCards = cards.where((c) => c.status == 'active');
          final card = activeCards.isEmpty ? null : activeCards.single;
          final snapshot = card == null
              ? null
              : jsonEncode(card.snapshot().toJson());
          if (row == null) {
            final id = await _db
                .into(_db.dailyReflections)
                .insert(
                  DailyReflectionsCompanion.insert(
                    periodId: periodId,
                    localDate: day,
                    practiceSnapshot: Value(snapshot),
                  ),
                );
            row = await (_db.select(
              _db.dailyReflections,
            )..where((r) => r.id.equals(id))).getSingle();
          } else if (snapshot != row.practiceSnapshot) {
            await (_db.update(_db.dailyReflections)..where(
                  (r) =>
                      r.id.equals(row!.id) &
                      r.completed.equals(false) &
                      r.observation.isNull(),
                ))
                .write(
                  DailyReflectionsCompanion(practiceSnapshot: Value(snapshot)),
                );
            row = await query.getSingle();
          }
        }
        return _entry(row);
      });

  @override
  Future<ReflectionEntry> openById(int id) async {
    final row = await (_db.select(
      _db.dailyReflections,
    )..where((r) => r.id.equals(id))).getSingle();
    final now = DateTime.now();
    if (!row.completed &&
        row.observation == null &&
        row.note.trim().isEmpty &&
        row.localDate == validatedStartDate(now, now)) {
      return open(row.periodId, DateTime.parse(row.localDate));
    }
    return _entry(row);
  }

  Future<ReflectionPracticeView> _practiceView(DailyReflection row) async {
    final now = DateTime.now();
    if (row.localDate != validatedStartDate(now, now)) {
      return const ReflectionPracticeView(live: false);
    }
    final period =
        await (_db.select(
              _db.recoveryPeriods,
            )..where((p) => p.id.equals(row.periodId) & p.closedAtUtc.isNull()))
            .getSingleOrNull();
    if (period == null) return const ReflectionPracticeView(live: false);
    final active = (await _practice.watch().first).where(
      (card) => card.status == 'active',
    );
    return ReflectionPracticeView(
      live: true,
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

  Future<void> _write(
    ReflectionEntry entry,
    bool complete, {
    bool hasVoice = false,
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
                      (complete && (entry.hasContent || hasVoice)),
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
  });

  Future<bool> afterVoiceDeletion(int reflectionId) async {
    final row = await (_db.select(
      _db.dailyReflections,
    )..where((r) => r.id.equals(reflectionId))).getSingle();
    if (!row.completed || _entry(row).hasContent) return row.completed;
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
