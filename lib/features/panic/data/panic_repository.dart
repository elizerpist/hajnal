import 'dart:convert';
import 'package:drift/drift.dart';
import '../../../core/database/hajnal_database.dart' hide SurvivalSession;
import '../application/panic_store.dart';
import '../domain/survival_session.dart';

class PanicRepository implements PanicStore {
  PanicRepository(this._db);
  final HajnalDatabase _db;

  @override
  Future<String> motivation() async =>
      (await (_db.select(
        _db.onboardingProfiles,
      )..where((p) => p.id.equals(1))).getSingleOrNull())?.motivation ??
      '';

  @override
  Future<SurvivalSession?> loadSession() async {
    final row = await (_db.select(
      _db.survivalSessions,
    )..where((p) => p.id.equals(1))).getSingleOrNull();
    return row == null
        ? null
        : SurvivalSession.fromJson(
            jsonDecode(row.payload) as Map<String, dynamic>,
          );
  }

  @override
  Future<void> saveSession(SurvivalSession session) async {
    await _db
        .into(_db.survivalSessions)
        .insertOnConflictUpdate(
          SurvivalSessionsCompanion.insert(
            id: const Value(1),
            payload: jsonEncode(session.toJson()),
          ),
        );
  }

  @override
  Future<int> saveNote(
    String body,
    DateTime now, {
    String? document,
    int? existingId,
    SurvivalSession? session,
  }) => _db.transaction(() async {
    final int id;
    if (existingId == null) {
      final active = await (_db.select(
        _db.recoveryPeriods,
      )..where((period) => period.closedAtUtc.isNull())).getSingleOrNull();
      if (active == null) throw StateError('No active recovery period');
      id = await _db
          .into(_db.survivalNotes)
          .insert(
            SurvivalNotesCompanion.insert(
              body: body,
              bodyDocument: Value(document),
              createdAtUtc: now.toUtc(),
              periodId: Value(active.id),
            ),
          );
    } else {
      id = existingId;
      final count =
          await (_db.update(
            _db.survivalNotes,
          )..where((note) => note.id.equals(id))).write(
            SurvivalNotesCompanion(
              body: Value(body),
              bodyDocument: Value(document),
            ),
          );
      if (count != 1) throw StateError('The saved note no longer exists');
    }
    if (session != null) await saveSession(session.copyWith(savedNoteId: id));
    return id;
  });
}
