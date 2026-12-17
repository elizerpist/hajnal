import '../domain/survival_session.dart';
import 'panic_store.dart';

/// History editing never replaces either unfinished survival session.
class PanicNoteEditingStore implements PanicDraftStore {
  PanicNoteEditingStore(this._store, this._session);
  final PanicDraftStore _store;
  SurvivalSession _session;

  @override
  Future<String> motivation() => _store.motivation();
  @override
  Future<SurvivalSession?> loadSession() async => _session;
  @override
  Future<void> saveSession(SurvivalSession session) async {
    final value = session.copyWith(noteRevision: _session.noteRevision);
    await _store.updatePublishedNote(value, session.startedAt);
    _session = value.copyWith(noteRevision: value.noteRevision + 1);
  }

  @override
  Future<int> ensureDraft(SurvivalSession session, DateTime now) async {
    final id = session.savedNoteId;
    if (id == null) throw StateError('No saved panic note');
    return id;
  }

  @override
  Future<int> saveNote(
    String body,
    DateTime now, {
    String? document,
    int? existingId,
    SurvivalSession? session,
  }) async {
    final current = (session ?? _session).copyWith(
      noteRevision: _session.noteRevision,
    );
    final id = await _store.updatePublishedNote(
      current.copyWith(note: body, noteDocument: document),
      now,
    );
    _session = current.copyWith(
      savedNoteId: id,
      note: body,
      noteDocument: document,
      noteRevision: current.noteRevision + 1,
    );
    return id;
  }

  @override
  Future<SurvivalSession?> loadPublishedNote(int id) =>
      _store.loadPublishedNote(id);
  @override
  Future<int> updatePublishedNote(SurvivalSession session, DateTime now) =>
      _store.updatePublishedNote(session, now);
  @override
  Future<void> restartSession(
    SurvivalSession session, {
    int? discardDraftId,
  }) async {
    throw StateError('History editing cannot restart a survival session');
  }
}
