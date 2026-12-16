import 'package:drift/drift.dart';
import '../../database/hajnal_database.dart' hide VoiceMemo;
import '../../database/hajnal_database.dart' as database show VoiceMemo;
import '../application/voice_ports.dart';

class VoiceRepository implements VoiceStore {
  VoiceRepository(
    this._db,
    this._afterDelete, {
    Future<bool> Function(int)? afterPanicDelete,
  }) : _afterPanicDelete = afterPanicDelete;
  final HajnalDatabase _db;
  final Future<bool> Function(int reflectionId) _afterDelete;
  final Future<bool> Function(int)? _afterPanicDelete;

  VoiceMemo _memo(database.VoiceMemo row) => VoiceMemo(
    id: row.memoId,
    owner: row.reflectionId != null
        ? VoiceOwner.reflection(row.reflectionId!)
        : row.meetingMemoryId != null
        ? VoiceOwner.meeting(row.meetingMemoryId!)
        : VoiceOwner.panic(row.survivalNoteId!),
    createdAt: row.createdAtUtc,
    duration: Duration(milliseconds: row.durationMs),
    byteLength: row.byteLength,
    displayTitle: row.displayTitle,
  );
  Expression<bool> _owner($VoiceMemosTable m, VoiceOwner owner) =>
      switch (owner.kind) {
        VoiceOwnerKind.reflection => m.reflectionId.equals(owner.id),
        VoiceOwnerKind.meeting => m.meetingMemoryId.equals(owner.id),
        VoiceOwnerKind.panic => m.survivalNoteId.equals(owner.id),
      };

  @override
  Stream<List<VoiceMemo>> watchOwner(VoiceOwner owner) =>
      (_db.select(_db.voiceMemos)
            ..where((m) => _owner(m, owner) & m.state.equals('ready'))
            ..orderBy([
              (m) => OrderingTerm.asc(m.createdAtUtc),
              (m) => OrderingTerm.asc(m.memoId),
            ]))
          .watch()
          .map((rows) => List.unmodifiable(rows.map(_memo)));

  @override
  Future<void> createPendingFor(
    String id,
    VoiceOwner owner,
    DateTime now,
  ) async {
    if (!RegExp(r'^[0-9a-f]{32}$').hasMatch(id)) {
      throw ArgumentError('Invalid memo id');
    }
    await _db
        .into(_db.voiceMemos)
        .insert(
          VoiceMemosCompanion.insert(
            memoId: id,
            reflectionId: Value(
              owner.kind == VoiceOwnerKind.reflection ? owner.id : null,
            ),
            meetingMemoryId: Value(
              owner.kind == VoiceOwnerKind.meeting ? owner.id : null,
            ),
            survivalNoteId: Value(
              owner.kind == VoiceOwnerKind.panic ? owner.id : null,
            ),
            createdAtUtc: now.toUtc(),
            state: const Value('starting'),
          ),
        );
  }

  @override
  Future<bool> confirmStarted(String id) async =>
      await (_db.update(_db.voiceMemos)
            ..where((m) => m.memoId.equals(id) & m.state.equals('starting')))
          .write(const VoiceMemosCompanion(state: Value('pending'))) ==
      1;

  @override
  Future<List<VoiceMemo>> starting() async => (await (_db.select(
    _db.voiceMemos,
  )..where((m) => m.state.equals('starting'))).get()).map(_memo).toList();

  @override
  Future<List<VoiceMemo>> pending() async => (await (_db.select(
    _db.voiceMemos,
  )..where((m) => m.state.equals('pending'))).get()).map(_memo).toList();
  @override
  Future<bool> markReady(String id, VoiceMedia media) async {
    if (media.duration <= Duration.zero || media.byteLength <= 0) {
      throw ArgumentError('Empty recording');
    }
    final count =
        await (_db.update(
          _db.voiceMemos,
        )..where((m) => m.memoId.equals(id) & m.state.equals('pending'))).write(
          VoiceMemosCompanion(
            state: const Value('ready'),
            durationMs: Value(media.duration.inMilliseconds),
            byteLength: Value(media.byteLength),
          ),
        );
    return count == 1;
  }

  @override
  Future<void> discard(String id) => _db.transaction(() async {
    await (_db.delete(_db.voiceMemos)..where((m) => m.memoId.equals(id))).go();
    await _db
        .into(_db.voiceCleanup)
        .insertOnConflictUpdate(VoiceCleanupCompanion.insert(memoId: id));
  });
  @override
  Future<bool> removeFor(String id, VoiceOwner owner) =>
      _db.transaction(() async {
        final count = await (_db.delete(
          _db.voiceMemos,
        )..where((m) => m.memoId.equals(id) & _owner(m, owner))).go();
        if (count != 1) {
          throw StateError('Memo no longer exists');
        }
        if (owner.kind == VoiceOwnerKind.panic) {
          final callback = _afterPanicDelete;
          if (callback == null) {
            throw StateError('Panic voice deletion owner is not configured');
          }
          return callback(owner.id);
        }
        return owner.kind == VoiceOwnerKind.reflection
            ? _afterDelete(owner.id)
            : true;
      });
  @override
  Future<void> renameFor(String id, VoiceOwner owner, String title) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Empty memo title');
    }
    final count =
        await (_db.update(_db.voiceMemos)..where(
              (m) =>
                  m.memoId.equals(id) &
                  _owner(m, owner) &
                  m.state.equals('ready'),
            ))
            .write(VoiceMemosCompanion(displayTitle: Value(trimmed)));
    if (count != 1) {
      throw StateError('Memo no longer exists or is not ready');
    }
  }

  @override
  Future<List<String>> cleanupTasks() async =>
      (await _db.select(_db.voiceCleanup).get())
          .map((row) => row.memoId)
          .toList();
  @override
  Future<void> finishCleanup(String id) async {
    await (_db.delete(
      _db.voiceCleanup,
    )..where((m) => m.memoId.equals(id))).go();
  }
}
