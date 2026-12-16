import '../domain/survival_session.dart';

abstract interface class PanicStore {
  Future<String> motivation();
  Future<SurvivalSession?> loadSession();
  Future<void> saveSession(SurvivalSession session);
  Future<int> saveNote(
    String body,
    DateTime now, {
    String? document,
    int? existingId,
    SurvivalSession? session,
  });
}

/// A backing note may own audio before the user publishes it to history.
abstract interface class PanicDraftStore implements PanicStore {
  Future<int> ensureDraft(SurvivalSession session, DateTime now);
  Future<void> restartSession(SurvivalSession session, {int? discardDraftId});
  Future<SurvivalSession?> loadPublishedNote(int id);
  Future<int> updatePublishedNote(SurvivalSession session, DateTime now);
}
