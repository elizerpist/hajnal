import 'history_deletion.dart';
import 'history_store.dart';

abstract interface class HistoryDeletionStore {
  Future<void> deleteEvent(HistoryEvent event);
  Future<void> deletePeriod(int periodId);
}

/// Stops audio before deleting and resumes the durable cleanup queue afterwards.
class HistoryDeletionCoordinator implements HistoryDeletion {
  HistoryDeletionCoordinator(
    this._store, {
    required Future<void> Function() stopAudio,
    required Future<void> Function() cleanupAudio,
    required Future<void> Function(int) revokeAttendance,
    required Future<void> Function(int) deleteSponsorTopic,
  }) : _stopAudio = stopAudio,
       _cleanupAudio = cleanupAudio,
       _revokeAttendance = revokeAttendance,
       _deleteSponsorTopic = deleteSponsorTopic;

  final HistoryDeletionStore _store;
  final Future<void> Function() _stopAudio, _cleanupAudio;
  final Future<void> Function(int) _revokeAttendance;
  final Future<void> Function(int) _deleteSponsorTopic;
  bool _running = false;

  Future<void> _run(Future<void> Function() operation) async {
    if (_running) throw StateError('A törlés már folyamatban van.');
    _running = true;
    var suspended = false;
    try {
      await _stopAudio();
      suspended = true;
      await operation();
    } finally {
      try {
        if (suspended) {
          try {
            await _cleanupAudio();
          } catch (_) {
            // Durable cleanup tasks remain queued for the next recovery.
          }
        }
      } finally {
        _running = false;
      }
    }
  }

  @override
  Future<void> deleteEvent(HistoryEvent event) => _run(() async {
    if (event.type == HistoryEventType.meeting) {
      final id = event.meetingOccurrenceId;
      if (id == null) throw StateError('Az esemény már nem található.');
      await _revokeAttendance(id);
    } else if (event.type == HistoryEventType.sponsor) {
      final id = event.sponsorTopicId;
      if (id == null) throw StateError('Az esemény már nem található.');
      await _deleteSponsorTopic(id);
    } else {
      await _store.deleteEvent(event);
    }
  });

  @override
  Future<void> deletePeriod(int periodId) =>
      _run(() => _store.deletePeriod(periodId));
}
