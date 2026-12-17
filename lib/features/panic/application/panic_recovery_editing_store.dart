import '../domain/survival_session.dart';
import 'panic_store.dart';

/// Recovery remains a private draft owned by its original variant/voice owner.
class PanicRecoveryEditingStore implements PanicDraftStore {
  PanicRecoveryEditingStore(this._store, this._key, this._session);
  final PanicDailyStore _store;
  final int _key;
  SurvivalSession _session;
  @override
  Future<String> motivation() => _store.motivation();
  @override
  Future<SurvivalSession?> loadSession() async => _session;
  @override
  Future<void> saveSession(SurvivalSession session) async {
    await _store.saveRecovery(_key, session);
    _session = session;
  }

  @override
  Future<int> ensureDraft(SurvivalSession session, DateTime now) =>
      _store.ensureRecoveryDraft(_key, session, now);
  @override
  Future<int> saveNote(
    String body,
    DateTime now, {
    String? document,
    int? existingId,
    SurvivalSession? session,
  }) => throw StateError(
    'A visszanyert piszkozat nem publikálható automatikusan.',
  );
  @override
  Future<SurvivalSession?> loadPublishedNote(int id) =>
      _store.loadPublishedNote(id);
  @override
  Future<int> updatePublishedNote(SurvivalSession session, DateTime now) =>
      throw StateError('A visszanyert piszkozat privát marad.');
  @override
  Future<void> restartSession(SurvivalSession session, {int? discardDraftId}) =>
      throw StateError('A piszkozat nem indít túlélőcsomagot.');
}
