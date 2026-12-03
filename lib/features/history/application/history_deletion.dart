import 'history_store.dart';

/// Coordinates a confirmed deletion; widgets never access storage.
abstract interface class HistoryDeletion {
  Future<void> deleteEvent(HistoryEvent event);
  Future<void> deletePeriod(int periodId);
}
