import 'package:drift/drift.dart';
import '../../database/hajnal_database.dart' hide VoiceMemo;
import '../../database/hajnal_database.dart' as database show VoiceMemo;
import '../application/voice_ports.dart';

class VoiceRepository implements VoiceStore {
  VoiceRepository(this._db, this._afterDelete);
  final HajnalDatabase _db;
  final Future<bool> Function(int reflectionId) _afterDelete;

  VoiceMemo _memo(database.VoiceMemo row) => VoiceMemo(
    id: row.memoId,
    reflectionId: row.reflectionId,
    createdAt: row.createdAtUtc,
    duration: Duration(milliseconds: row.durationMs),
    byteLength: row.byteLength,
  );
  @override
  Stream<List<VoiceMemo>> watchReady(int reflectionId) =>
      (_db.select(_db.voiceMemos)
            ..where(
              (m) =>
                  m.reflectionId.equals(reflectionId) & m.state.equals('ready'),
            )
            ..orderBy([
              (m) => OrderingTerm.asc(m.createdAtUtc),
              (m) => OrderingTerm.asc(m.memoId),
            ]))
          .watch()
          .map((rows) => List.unmodifiable(rows.map(_memo)));
  @override
  Future<void> createPending(String id, int reflectionId, DateTime now) async {
    if (!RegExp(r'^[0-9a-f]{32}$').hasMatch(id)) {
      throw ArgumentError('Invalid memo id');
    }
    await _db
        .into(_db.voiceMemos)
        .insert(
          VoiceMemosCompanion.insert(
            memoId: id,
            reflectionId: reflectionId,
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
  Future<bool> removeMemo(String id, int reflectionId) =>
      _db.transaction(() async {
        final count =
            await (_db.delete(_db.voiceMemos)..where(
                  (m) =>
                      m.memoId.equals(id) & m.reflectionId.equals(reflectionId),
                ))
                .go();
        if (count != 1) throw StateError('Memo no longer exists');
        return _afterDelete(reflectionId);
      });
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
