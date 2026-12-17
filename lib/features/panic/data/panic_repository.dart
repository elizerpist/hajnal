import 'dart:convert';
import 'dart:math';
import 'package:drift/drift.dart';
import '../../../core/database/hajnal_database.dart' hide SurvivalSession;
import '../../../core/database/daily_entry_slots.dart';
import '../../../core/editor/application/writing_title.dart';
import '../../recovery/domain/calendar.dart';
import '../application/panic_store.dart';
import '../application/survival_variant.dart';
import '../domain/survival_session.dart';
import '../domain/survival_v2_station.dart';

/// One persistence owner for route snapshots, private drafts and published notes.
class PanicRepository implements PanicDailyStore {
  PanicRepository(this._db, {this.variant = SurvivalVariant.legacy});
  final HajnalDatabase _db;
  final SurvivalVariant variant;
  final _leases = <String, ({int revision, int noteRevision})>{};
  final _recoveryOrigins = <String, SurvivalVariant>{};

  Future<T> _withLease<T>(
    SurvivalSession? session,
    Future<T> Function() action,
  ) async {
    final token = session?.routeToken;
    final before = _leases[token];
    try {
      return await action();
    } catch (error) {
      if (token != null && before != null) _leases[token] = before;
      if (error is PanicDraftConflict &&
          session != null &&
          _valuable(session)) {
        await _db.transaction(() async {
          final owner = session.savedNoteId ?? session.draftNoteId;
          if (owner != null &&
              await (_db.select(
                    _db.survivalNotes,
                  )..where((n) => n.id.equals(owner))).getSingleOrNull() ==
                  null) {
            throw PanicDraftConflict.deleted();
          }
          await _archive(
            session,
            'conflict-${token ?? session.savedNoteId}',
            _recoveryOrigins[token] ?? variant,
            updateExisting: true,
          );
        });
      }
      rethrow;
    }
  }

  String _token() =>
      '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(0x7fffffff)}';
  String _day(DateTime now) => validatedStartDate(now.toLocal(), now.toLocal());
  int _dailyKey(String day) => -int.parse(day.replaceAll('-', ''));
  Map<String, dynamic> _decode(String payload) =>
      jsonDecode(payload) as Map<String, dynamic>;

  @override
  Future<String> motivation() async =>
      (await (_db.select(
        _db.onboardingProfiles,
      )..where((p) => p.id.equals(1))).getSingleOrNull())?.motivation ??
      '';

  Future<Map<String, dynamic>?> _payload(int key) async {
    final row = await (_db.select(
      _db.survivalSessions,
    )..where((s) => s.id.equals(key))).getSingleOrNull();
    return row == null ? null : _decode(row.payload);
  }

  Future<void> _put(int key, Map<String, dynamic> payload) async {
    await _db
        .into(_db.survivalSessions)
        .insertOnConflictUpdate(
          SurvivalSessionsCompanion.insert(
            id: Value(key),
            payload: jsonEncode(payload),
          ),
        );
  }

  bool _valuable(SurvivalSession s) =>
      s.note.trim().isNotEmpty ||
      s.noteDocument != null ||
      (s.title?.trim().isNotEmpty ?? false) ||
      s.savedNoteId != null ||
      s.draftNoteId != null;

  Future<int> _archive(
    SurvivalSession session,
    String source,
    SurvivalVariant origin, {
    bool updateExisting = false,
  }) async {
    var next = 100;
    for (final row in await _db.select(_db.survivalSessions).get()) {
      if (row.id < 100) continue;
      if (row.id >= next) next = row.id + 1;
      final payload = _decode(row.payload);
      if (payload['recoverySource'] == source) {
        // A claimed recovery has its own editor; late callbacks get a new copy.
        if (updateExisting && payload['recoveryClaimed'] == true) continue;
        if (updateExisting) {
          await _put(row.id, {
            ...session.toJson(),
            'recoverySource': source,
            'recoveryVariant': origin.name,
            'privateRevision': (payload['privateRevision'] as int? ?? 0) + 1,
          });
        }
        return row.id;
      }
    }
    await _put(next, {
      ...session.toJson(),
      'recoverySource': source,
      'recoveryVariant': origin.name,
      'privateRevision': 0,
    });
    return next;
  }

  Future<void> _preserveLegacy() async {
    for (final origin in SurvivalVariant.values) {
      final payload = await _payload(origin.sessionKey);
      if (payload == null || payload['localDate'] != null) continue;
      var old = SurvivalSession.fromJson(payload);
      if (!_valuable(old)) continue;
      // The old JSON stores UTC instants but no original zone: the same
      // conservative one-time UTC calendar date as the schema migration.
      old = old.copyWith(
        localDate: old.startedAt.toUtc().toIso8601String().substring(0, 10),
      );
      final owner = old.savedNoteId ?? old.draftNoteId;
      if (owner != null) {
        final note = await (_db.select(
          _db.survivalNotes,
        )..where((n) => n.id.equals(owner))).getSingleOrNull();
        if (note != null) old = old.copyWith(noteRevision: note.revision);
      }
      await _archive(old, 'legacy-${origin.sessionKey}', origin);
    }
  }

  SurvivalSession _fresh(SurvivalSession content, DateTime now, String token) =>
      SurvivalSession(
        startedAt: now,
        localDate: content.localDate,
        routeToken: token,
        note: content.note,
        noteDocument: content.noteDocument,
        title: content.title,
        savedNoteId: content.savedNoteId,
        draftNoteId: content.draftNoteId,
        noteRevision: content.noteRevision,
      );
  SurvivalSession _fromNote(SurvivalNote note) => SurvivalSession(
    startedAt: note.createdAtUtc,
    step: SurvivalV2Station.writing.storageId,
    routeToken: _token(),
    localDate: note.localDate,
    note: note.body,
    noteDocument: note.bodyDocument,
    title: note.title,
    noteRevision: note.revision,
    savedNoteId: note.published ? note.id : null,
    draftNoteId: note.published ? null : note.id,
  );

  @override
  Future<SurvivalSession> openDailySession(
    DateTime now,
  ) => _db.transaction(() async {
    await _preserveLegacy();
    final day = _day(now);
    // A new day must not adopt yesterday's private writing, but it remains
    // recoverable through the same explicit archive editor.
    for (final row in await _db.select(_db.survivalSessions).get()) {
      if (row.id >= 0) continue;
      final previous = _decode(row.payload);
      final pending = SurvivalSession.fromJson(previous);
      if (pending.localDate != day &&
          (previous['privateDirty'] == true || pending.savedNoteId == null) &&
          _valuable(pending)) {
        await _archive(
          pending,
          'previous-day-${row.id}-${previous['privateRevision']}',
          SurvivalVariant.values.byName(
            previous['privateVariant'] as String? ?? variant.name,
          ),
        );
      }
    }
    final key = _dailyKey(day);
    var payload = await _payload(key);
    final owner = await dailyEntryOwnerId(_db, DailyEntryKind.panic, day);
    SurvivalSession content;
    if (payload != null) {
      content = SurvivalSession.fromJson(payload);
      if (owner != null &&
          (content.savedNoteId ?? content.draftNoteId) != owner) {
        if (_valuable(content)) {
          await _archive(
            content,
            'daily-owner-$key-${payload['privateRevision']}',
            SurvivalVariant.values.byName(
              payload['privateVariant'] as String? ?? variant.name,
            ),
          );
        }
        content = _fromNote(
          await (_db.select(
            _db.survivalNotes,
          )..where((n) => n.id.equals(owner))).getSingle(),
        );
        payload = {
          ...content.toJson(),
          'privateRevision': payload['privateRevision'] as int? ?? 0,
          'privateDirty': false,
          'privateVariant': variant.name,
        };
        await _put(key, payload);
      }
    } else {
      content = owner == null
          ? SurvivalSession(startedAt: now, localDate: day)
          : _fromNote(
              await (_db.select(
                _db.survivalNotes,
              )..where((n) => n.id.equals(owner))).getSingle(),
            );
      final old = (await _listRecoveries())
          .where(
            (r) =>
                r.session.localDate == day &&
                (owner == null ||
                    (r.session.savedNoteId ?? r.session.draftNoteId) == owner),
          )
          .toList();
      // Exactly one old owner can be resumed safely. Conflicting old drafts
      // remain available by original variant; never choose or merge them.
      if (old.length == 1) content = old.single.session;
      payload = {...content.toJson(), 'privateRevision': 0};
      await _put(key, payload);
    }
    final token = _token();
    final fresh = _fresh(content, now, token);
    final revision = (payload['privateRevision'] as int? ?? 0) + 1;
    await _put(key, {...payload, 'privateRevision': revision});
    _leases[token] = (revision: revision, noteRevision: content.noteRevision);
    await _put(variant.sessionKey, fresh.toJson());
    return fresh;
  });

  @override
  Future<SurvivalSession?> loadSession() async {
    final payload = await _payload(variant.sessionKey);
    if (payload == null) return null;
    final owner = payload['savedNoteId'] ?? payload['draftNoteId'];
    if (owner is int &&
        await (_db.select(
              _db.survivalNotes,
            )..where((n) => n.id.equals(owner))).getSingleOrNull() ==
            null) {
      for (final key in [
        'savedNoteId',
        'draftNoteId',
        'title',
        'noteDocument',
      ]) {
        payload.remove(key);
      }
      payload['note'] = '';
    }
    final session = SurvivalSession.fromJson(payload);
    if (session.step >= variant.stepCount) {
      throw const FormatException('Invalid variant step');
    }
    return session;
  }

  Future<void> _writePrivate(
    int key,
    SurvivalSession session, {
    bool routeSnapshot = true,
  }) => _withLease(
    session,
    () => _db.transaction(() async {
      final token = session.routeToken;
      final lease = _leases[token];
      final old = await _payload(key);
      if (lease == null ||
          old == null ||
          (old['privateRevision'] as int? ?? 0) != lease.revision) {
        throw PanicDraftConflict();
      }
      final revision = lease.revision + 1;
      final value = session.copyWith(noteRevision: lease.noteRevision);
      final owner = value.savedNoteId ?? value.draftNoteId;
      final note = owner == null
          ? null
          : await (_db.select(
              _db.survivalNotes,
            )..where((n) => n.id.equals(owner))).getSingleOrNull();
      final dirty =
          note == null ||
          value.note != note.body ||
          value.noteDocument != note.bodyDocument ||
          normalizedWritingTitle(value.title) != note.title;
      await _put(key, {
        ...old,
        ...value.toJson(),
        'privateRevision': revision,
        'privateDirty': dirty,
        'privateVariant': variant.name,
      });
      if (routeSnapshot) await _put(variant.sessionKey, value.toJson());
      _leases[token!] = (revision: revision, noteRevision: lease.noteRevision);
    }),
  );

  @override
  Future<void> saveSession(SurvivalSession session) async {
    if (session.step >= variant.stepCount) {
      throw const FormatException('Invalid variant step');
    }
    if (session.localDate != null && session.routeToken != null) {
      await _writePrivate(_dailyKey(session.localDate!), session);
    } else {
      await _put(variant.sessionKey, session.toJson());
    }
  }

  @override
  Future<List<PanicDraftRecovery>> recoveryDrafts() =>
      _db.transaction(() async {
        await _preserveLegacy();
        return _listRecoveries();
      });
  Future<List<PanicDraftRecovery>> _listRecoveries() async => [
    for (final row in await _db.select(_db.survivalSessions).get())
      if (row.id >= 100 && _decode(row.payload)['recoveryVariant'] != null)
        PanicDraftRecovery(
          row.id,
          SurvivalVariant.values.byName(
            _decode(row.payload)['recoveryVariant'] as String,
          ),
          SurvivalSession.fromJson(_decode(row.payload)),
        ),
  ];
  @override
  Future<SurvivalSession?> openRecovery(int key) => _db.transaction(() async {
    final payload = await _payload(key);
    if (key < 100 || payload == null || payload['recoveryVariant'] == null) {
      return null;
    }
    final old = SurvivalSession.fromJson(payload);
    final token = _token();
    final revision = (payload['privateRevision'] as int? ?? 0) + 1;
    await _put(key, {
      ...payload,
      'recoveryClaimed': true,
      'privateRevision': revision,
    });
    _recoveryOrigins[token] = SurvivalVariant.values.byName(
      payload['recoveryVariant'] as String,
    );
    _leases[token] = (revision: revision, noteRevision: old.noteRevision);
    return old.copyWith(
      step: SurvivalV2Station.writing.storageId,
      routeToken: token,
    );
  });

  @override
  Future<void> saveRecovery(int key, SurvivalSession session) =>
      _writePrivate(key, session, routeSnapshot: false);

  Future<int> _activePeriod() async {
    final active = await (_db.select(
      _db.recoveryPeriods,
    )..where((p) => p.closedAtUtc.isNull())).getSingleOrNull();
    if (active == null) throw StateError('No active recovery period');
    return active.id;
  }

  Future<int> _ensureOwner(SurvivalSession session, DateTime now) async {
    final owner = session.savedNoteId ?? session.draftNoteId;
    if (owner != null) {
      if (await (_db.select(
            _db.survivalNotes,
          )..where((n) => n.id.equals(owner))).getSingleOrNull() ==
          null) {
        throw StateError('The saved note no longer exists');
      }
      return owner;
    }
    return _db
        .into(_db.survivalNotes)
        .insert(
          SurvivalNotesCompanion.insert(
            body: session.note,
            bodyDocument: Value(session.noteDocument),
            title: Value(normalizedWritingTitle(session.title)),
            createdAtUtc: now.toUtc(),
            localDate: Value(session.localDate ?? _day(now)),
            periodId: Value(await _activePeriod()),
            published: const Value(false),
          ),
        );
  }

  @override
  Future<int> ensureDraft(SurvivalSession session, DateTime now) => _withLease(
    session,
    () => _db.transaction(() async {
      final id = await _ensureOwner(session, now);
      await saveSession(session.copyWith(draftNoteId: id));
      return id;
    }),
  );
  @override
  Future<int> ensureRecoveryDraft(
    int key,
    SurvivalSession session,
    DateTime now,
  ) => _withLease(
    session,
    () => _db.transaction(() async {
      final id = await _ensureOwner(session, now);
      await saveRecovery(key, session.copyWith(draftNoteId: id));
      return id;
    }),
  );

  @override
  Future<void> restartSession(SurvivalSession session, {int? discardDraftId}) =>
      saveSession(session);

  @override
  Future<SurvivalSession?> loadPublishedNote(int id) async {
    final note =
        await (_db.select(_db.survivalNotes)
              ..where((n) => n.id.equals(id) & n.published.equals(true)))
            .getSingleOrNull();
    return note == null ? null : _fromNote(note);
  }

  Future<int> _saveNote(
    String body,
    DateTime now, {
    String? document,
    int? existingId,
    String? title,
    String? localDate,
    int? expectedRevision,
    bool allowEmpty = false,
  }) async {
    final day = localDate ?? _day(now);
    final owner =
        existingId ?? await dailyEntryOwnerId(_db, DailyEntryKind.panic, day);
    final previous = owner == null
        ? null
        : await (_db.select(
            _db.survivalNotes,
          )..where((n) => n.id.equals(owner))).getSingleOrNull();
    if (owner != null && previous == null) {
      throw StateError('The saved note no longer exists');
    }
    if (expectedRevision != null &&
        previous != null &&
        previous.revision != expectedRevision) {
      throw PanicDraftConflict();
    }
    var publish = body.trim().isNotEmpty;
    if (!publish && owner != null) {
      publish =
          await (_db.select(_db.voiceMemos)
                ..where(
                  (m) =>
                      m.survivalNoteId.equals(owner) & m.state.equals('ready'),
                )
                ..limit(1))
              .getSingleOrNull() !=
          null;
    }
    if (!publish && !allowEmpty) throw ArgumentError('Empty panic note');
    if (owner == null) {
      return _db
          .into(_db.survivalNotes)
          .insert(
            SurvivalNotesCompanion.insert(
              body: body,
              bodyDocument: Value(document),
              title: Value(normalizedWritingTitle(title)),
              createdAtUtc: now.toUtc(),
              periodId: Value(await _activePeriod()),
              localDate: Value(day),
              published: Value(publish),
            ),
          );
    }
    final count =
        await (_db.update(_db.survivalNotes)..where(
              (n) => n.id.equals(owner) & n.revision.equals(previous!.revision),
            ))
            .write(
              SurvivalNotesCompanion(
                body: Value(body),
                bodyDocument: Value(document),
                title: Value(normalizedWritingTitle(title)),
                published: Value(publish),
                revision: Value(previous!.revision + 1),
              ),
            );
    if (count != 1) throw PanicDraftConflict();
    return owner;
  }

  @override
  Future<int> saveNote(
    String body,
    DateTime now, {
    String? document,
    int? existingId,
    SurvivalSession? session,
  }) => _withLease(
    session,
    () => _db.transaction(() async {
      final daily = session?.localDate != null && session?.routeToken != null;
      final lease = _leases[session?.routeToken];
      if (daily) {
        final payload = await _payload(_dailyKey(session!.localDate!));
        if (lease == null || payload?['privateRevision'] != lease.revision) {
          throw PanicDraftConflict();
        }
      }
      final day = session?.localDate ?? _day(now);
      final publishedOwner = await dailyEntryOwnerId(
        _db,
        DailyEntryKind.panic,
        day,
      );
      if (daily && publishedOwner != null && publishedOwner != existingId) {
        throw PanicDraftConflict();
      }
      final id = await _saveNote(
        body,
        now,
        document: document,
        existingId: existingId,
        title: session?.title,
        localDate: day,
        expectedRevision: daily && existingId != null
            ? lease!.noteRevision
            : null,
      );
      if (session != null) {
        if (daily) {
          final note = await (_db.select(
            _db.survivalNotes,
          )..where((n) => n.id.equals(id))).getSingle();
          _leases[session.routeToken!] = (
            revision: lease!.revision,
            noteRevision: note.revision,
          );
        }
        await saveSession(session.copyWith(savedNoteId: id));
      }
      return id;
    }),
  );

  @override
  Future<int> updatePublishedNote(SurvivalSession session, DateTime now) =>
      _withLease(
        session,
        () => _db.transaction(() async {
          final id = session.savedNoteId;
          if (id == null) throw StateError('No published note');
          await _saveNote(
            session.note,
            now,
            document: session.noteDocument,
            title: session.title,
            existingId: id,
            expectedRevision: session.noteRevision,
            allowEmpty: true,
          );
          await _refreshSavedSessions(
            id,
            session.note,
            session.noteDocument,
            session.title,
            session.noteRevision + 1,
          );
          return id;
        }),
      );

  Future<void> _refreshSavedSessions(
    int id,
    String body,
    String? document,
    String? title,
    int revision,
  ) async {
    for (final row in await _db.select(_db.survivalSessions).get()) {
      if (row.id >= 100) continue;
      final payload = _decode(row.payload);
      if (payload['savedNoteId'] != id && payload['draftNoteId'] != id) {
        continue;
      }
      if (row.id < 0 && payload['privateDirty'] == true) {
        final pending = SurvivalSession.fromJson(payload);
        if (_valuable(pending)) {
          await _archive(
            pending,
            'displaced-${row.id}-${payload['privateRevision']}',
            SurvivalVariant.values.byName(
              payload['privateVariant'] as String? ?? variant.name,
            ),
          );
        }
      }
      payload['note'] = body;
      payload['privateDirty'] = false;
      payload['noteRevision'] = revision;
      payload['privateRevision'] =
          (payload['privateRevision'] as int? ?? 0) + 1;
      if (normalizedWritingTitle(title) == null) {
        payload.remove('title');
      } else {
        payload['title'] = normalizedWritingTitle(title);
      }
      if (document == null) {
        payload.remove('noteDocument');
      } else {
        payload['noteDocument'] = jsonDecode(document);
      }
      await _put(row.id, payload);
    }
  }

  Future<void> renameNote(int noteId, String title) =>
      _db.transaction(() async {
        final note = await (_db.select(
          _db.survivalNotes,
        )..where((n) => n.id.equals(noteId))).getSingleOrNull();
        if (note == null) throw StateError('A pánikjegyzet már nem található.');
        await (_db.update(
          _db.survivalNotes,
        )..where((n) => n.id.equals(noteId))).write(
          SurvivalNotesCompanion(
            title: Value(normalizedWritingTitle(title)),
            revision: Value(note.revision + 1),
          ),
        );
        await _refreshSavedSessions(
          noteId,
          note.body,
          note.bodyDocument,
          title,
          note.revision + 1,
        );
      });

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

  Future<void> forgetDeletedNotes(Set<int> ids) async {
    if (ids.isEmpty) return;
    for (final row in await _db.select(_db.survivalSessions).get()) {
      final payload = _decode(row.payload);
      if (!ids.contains(payload['savedNoteId']) &&
          !ids.contains(payload['draftNoteId'])) {
        continue;
      }
      for (final key in [
        'savedNoteId',
        'draftNoteId',
        'noteDocument',
        'title',
      ]) {
        payload.remove(key);
      }
      payload['note'] = '';
      payload['noteRevision'] = 0;
      payload['privateRevision'] =
          (payload['privateRevision'] as int? ?? 0) + 1;
      await _put(row.id, payload);
    }
  }
}
