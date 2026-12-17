import '../../../core/editor/application/daily_entry_conflict.dart';
import '../domain/survival_session.dart';
import 'survival_variant.dart';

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

/// A live conflict is recovered; an explicit owner deletion stays deleted.
class PanicDraftConflict extends DailyEntryConflict {
  PanicDraftConflict()
    : super(
        'A jegyzet közben másik helyen változott. A saját változatod a visszanyerhető piszkozatok között megmaradt.',
      );
  PanicDraftConflict.deleted()
    : super(
        'A jegyzetet időközben törölték. A korábbi ablak nem mentheti vissza.',
      );
}

class PanicDraftRecovery {
  const PanicDraftRecovery(this.id, this.variant, this.session);
  final int id;
  final SurvivalVariant variant;
  final SurvivalSession session;
}

/// The private daily draft is independent of route progress and publication.
abstract interface class PanicDailyStore implements PanicDraftStore {
  Future<SurvivalSession> openDailySession(DateTime now);
  Future<List<PanicDraftRecovery>> recoveryDrafts();
  Future<SurvivalSession?> openRecovery(int key);
  Future<void> saveRecovery(int key, SurvivalSession session);
  Future<int> ensureRecoveryDraft(
    int key,
    SurvivalSession session,
    DateTime now,
  );
}
