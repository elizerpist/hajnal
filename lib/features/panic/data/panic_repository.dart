import 'dart:convert';
import 'package:drift/drift.dart';
import '../../../core/database/hajnal_database.dart' hide SurvivalSession;
import '../application/panic_store.dart';
import '../application/survival_variant.dart';
import '../domain/survival_session.dart';
import '../../../core/editor/application/writing_title.dart';

class PanicRepository implements PanicDraftStore {
  PanicRepository(this._db, {this.variant = SurvivalVariant.legacy});
  final HajnalDatabase _db;
  final SurvivalVariant variant;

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
    )..where((p) => p.id.equals(variant.sessionKey))).getSingleOrNull();
    if (row == null) {
      return null;
    }
    final payload = jsonDecode(row.payload) as Map<String, dynamic>;
    final savedId = payload['savedNoteId'];
    if (savedId is int) {
      final note = await (_db.select(
        _db.survivalNotes,
      )..where((n) => n.id.equals(savedId))).getSingleOrNull();
      if (note == null) {
        payload.remove('savedNoteId');
        payload.remove('draftNoteId');
        payload.remove('title');
        payload.remove('noteDocument');
        payload['note'] = '';
      }
    }
    final session = SurvivalSession.fromJson(payload);
    if (session.step >= variant.stepCount) {
      throw const FormatException('Invalid variant step');
    }
    return session;
  }

  @override
  Future<void> saveSession(SurvivalSession session) async {
    if (session.step >= variant.stepCount) {
      throw const FormatException('Invalid variant step');
    }
    await _db
        .into(_db.survivalSessions)
        .insertOnConflictUpdate(
          SurvivalSessionsCompanion.insert(
            id: Value(variant.sessionKey),
            payload: jsonEncode(session.toJson()),
          ),
        );
  }

  Future<bool> afterVoiceDeletion(int noteId) async {
    final note = await (_db.select(
      _db.survivalNotes,
    )..where((n) => n.id.equals(noteId))).getSingle();
    final ready =
        await (_db.select(_db.voiceMemos)
              ..where(
                (m) =>
                    m.survivalNoteId.equals(noteId) & m.state.equals('ready'),
              )
              ..limit(1))
            .getSingleOrNull();
    if (note.body.trim().isEmpty && ready == null) {
      await (_db.update(_db.survivalNotes)..where((n) => n.id.equals(noteId)))
          .write(const SurvivalNotesCompanion(published: Value(false)));
      return false;
    }
    return note.published;
  }

  Future<void> renameNote(int noteId, String title) =>
      _db.transaction(() async {
        final normalized = normalizedWritingTitle(title);
        final count =
            await (_db.update(_db.survivalNotes)
                  ..where((n) => n.id.equals(noteId)))
                .write(SurvivalNotesCompanion(title: Value(normalized)));
        if (count != 1) {
          throw StateError('A pánikjegyzet már nem található.');
        }
        await _refreshSavedSessions(noteId, (payload) {
          if (normalized == null) {
            payload.remove('title');
          } else {
            payload['title'] = normalized;
          }
        });
      });

  Future<void> _refreshSavedSessions(
    int noteId,
    void Function(Map<String, dynamic>) update,
  ) async {
    for (final row in await _db.select(_db.survivalSessions).get()) {
      final payload = jsonDecode(row.payload) as Map<String, dynamic>;
      if (payload['savedNoteId'] != noteId) {
        continue;
      }
      update(payload);
      await (_db.update(
        _db.survivalSessions,
      )..where((s) => s.id.equals(row.id))).write(
        SurvivalSessionsCompanion(payload: Value(jsonEncode(payload))),
      );
    }
  }

  Future<void> forgetDeletedNotes(Set<int> ids) async {
    if (ids.isEmpty) {
      return;
    }
    for (final row in await _db.select(_db.survivalSessions).get()) {
      final payload = jsonDecode(row.payload) as Map<String, dynamic>;
      if (!ids.contains(payload['savedNoteId']) &&
          !ids.contains(payload['draftNoteId'])) {
        continue;
      }
      payload.remove('savedNoteId');
      payload.remove('draftNoteId');
      payload.remove('noteDocument');
      payload.remove('title');
      payload['note'] = '';
      await (_db.update(
        _db.survivalSessions,
      )..where((s) => s.id.equals(row.id))).write(
        SurvivalSessionsCompanion(payload: Value(jsonEncode(payload))),
      );
    }
  }

  Future<int> _activePeriod() async {
    final active = await (_db.select(
      _db.recoveryPeriods,
    )..where((period) => period.closedAtUtc.isNull())).getSingleOrNull();
    if (active == null) {
      throw StateError('No active recovery period');
    }
    return active.id;
  }

  @override
  Future<int> ensureDraft(SurvivalSession session, DateTime now) =>
      _db.transaction(() async {
        final existing = session.savedNoteId ?? session.draftNoteId;
        if (existing != null) {
          if (await (_db.select(
                _db.survivalNotes,
              )..where((n) => n.id.equals(existing))).getSingleOrNull() ==
              null) {
            throw StateError('The saved note no longer exists');
          }
          return existing;
        }
        final id = await _db
            .into(_db.survivalNotes)
            .insert(
              SurvivalNotesCompanion.insert(
                body: session.note,
                bodyDocument: Value(session.noteDocument),
                title: Value(normalizedWritingTitle(session.title)),
                createdAtUtc: now.toUtc(),
                periodId: Value(await _activePeriod()),
                published: const Value(false),
              ),
            );
        await saveSession(session.copyWith(draftNoteId: id));
        return id;
      });

  @override
  Future<void> restartSession(SurvivalSession session, {int? discardDraftId}) =>
      _db.transaction(() async {
        await saveSession(session);
        if (discardDraftId != null) {
          await (_db.delete(_db.survivalNotes)..where(
                (n) => n.id.equals(discardDraftId) & n.published.equals(false),
              ))
              .go();
        }
      });

  @override
  Future<SurvivalSession?> loadPublishedNote(int id) async {
    final note =
        await (_db.select(_db.survivalNotes)
              ..where((n) => n.id.equals(id) & n.published.equals(true)))
            .getSingleOrNull();
    return note == null
        ? null
        : SurvivalSession(
            startedAt: note.createdAtUtc,
            step: 2,
            note: note.body,
            noteDocument: note.bodyDocument,
            title: note.title,
            savedNoteId: note.id,
          );
  }

  @override
  Future<int> updatePublishedNote(SurvivalSession session, DateTime now) =>
      _db.transaction(() async {
        final id = session.savedNoteId;
        if (id == null) {
          throw StateError('No published note');
        }
        if (await (_db.select(
              _db.survivalNotes,
            )..where((n) => n.id.equals(id))).getSingleOrNull() ==
            null) {
          throw StateError('The saved note no longer exists');
        }
        await _saveNote(
          session.note,
          now,
          document: session.noteDocument,
          existingId: id,
          title: session.title,
          allowEmpty: true,
        );
        await _refreshSavedSessions(id, (payload) {
          payload['note'] = session.note;
          final title = normalizedWritingTitle(session.title);
          if (title == null) {
            payload.remove('title');
          } else {
            payload['title'] = title;
          }
          if (session.noteDocument == null) {
            payload.remove('noteDocument');
          } else {
            payload['noteDocument'] = jsonDecode(session.noteDocument!);
          }
        });
        return id;
      });

  @override
  Future<int> saveNote(
    String body,
    DateTime now, {
    String? document,
    int? existingId,
    SurvivalSession? session,
  }) => _db.transaction(() async {
    final id = await _saveNote(
      body,
      now,
      document: document,
      existingId: existingId,
      title: session?.title,
    );
    if (session != null) {
      await saveSession(session.copyWith(savedNoteId: id));
    }
    return id;
  });

  Future<int> _saveNote(
    String body,
    DateTime now, {
    String? document,
    int? existingId,
    String? title,
    bool allowEmpty = false,
  }) async {
    var publish = body.trim().isNotEmpty;
    if (!publish) {
      final owner = existingId;
      final audio = owner == null
          ? null
          : await (_db.select(_db.voiceMemos)
                  ..where(
                    (m) =>
                        m.survivalNoteId.equals(owner) &
                        m.state.equals('ready'),
                  )
                  ..limit(1))
                .getSingleOrNull();
      publish = audio != null;
      if (!publish && !allowEmpty) {
        throw ArgumentError('Empty panic note');
      }
    }
    final int id;
    if (existingId == null) {
      id = await _db
          .into(_db.survivalNotes)
          .insert(
            SurvivalNotesCompanion.insert(
              body: body,
              bodyDocument: Value(document),
              createdAtUtc: now.toUtc(),
              periodId: Value(await _activePeriod()),
              title: Value(normalizedWritingTitle(title)),
              published: Value(publish),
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
              title: Value(normalizedWritingTitle(title)),
              published: Value(publish),
            ),
          );
      if (count != 1) {
        throw StateError('The saved note no longer exists');
      }
    }
    return id;
  }
}
