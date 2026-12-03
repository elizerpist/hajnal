import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../core/lifecycle/operation_tracker.dart';
import 'meeting_store.dart';

class MeetingsController extends ChangeNotifier {
  MeetingsController(this.store, {DateTime Function()? clock})
    : now = clock ?? DateTime.now,
      selected = DateUtilsDay.day((clock ?? DateTime.now)()) {
    month = DateTime(selected.year, selected.month);
    _watch();
    _watchList();
  }
  final MeetingStore store;
  final DateTime Function() now;
  DateTime selected;
  late DateTime month;
  bool calendar = true;
  bool past = false;
  List<MeetingOccurrence> occurrences = const [];
  List<MeetingOccurrence> listOccurrences = const [];
  List<MeetingOccurrence> recentOccurrences = const [];
  int pastPage = 0;
  Object? error;
  StreamSubscription<List<MeetingOccurrence>>? _subscription, _listSubscription;
  bool _disposed = false;
  final _operations = OperationTracker();
  Future<void>? _closing;

  void _watch() {
    unawaited(_subscription?.cancel());
    final start = DateTime(month.year, month.month, -6);
    final end = DateTime(month.year, month.month + 1, 8);
    _subscription = store
        .watchRange(start, end)
        .listen(
          (value) {
            occurrences = value;
            error = null;
            if (!_disposed) notifyListeners();
          },
          onError: (Object value) {
            error = value;
            if (!_disposed) notifyListeners();
          },
        );
  }

  void _watchList() {
    unawaited(_listSubscription?.cancel());
    final today = DateUtilsDay.day(now());
    final end = pastPage == 0
        ? today.add(const Duration(days: 91))
        : today.subtract(Duration(days: pastPage * 120));
    final start = today.subtract(Duration(days: (pastPage + 1) * 120));
    _listSubscription = store
        .watchRange(start, end)
        .listen(
          (value) {
            listOccurrences = value;
            if (pastPage == 0) recentOccurrences = value;
            error = null;
            if (!_disposed) notifyListeners();
          },
          onError: (Object value) {
            error = value;
            if (!_disposed) notifyListeners();
          },
        );
  }

  void movePastPage(int delta) {
    pastPage = (pastPage + delta).clamp(0, 1000);
    _watchList();
    notifyListeners();
  }

  void select(DateTime value) {
    selected = DateUtilsDay.day(value);
    final next = DateTime(selected.year, selected.month);
    if (month != next) {
      month = next;
      _watch();
    }
    notifyListeners();
  }

  void moveMonth(int delta) {
    month = DateTime(month.year, month.month + delta);
    selected = month;
    _watch();
    notifyListeners();
  }

  void switchView(bool value) {
    calendar = value;
    notifyListeners();
  }

  void selectPast(bool value) {
    past = value;
    if (!value && pastPage != 0) {
      pastPage = 0;
      _watchList();
    }
    notifyListeners();
  }

  List<MeetingOccurrence> get selectedMeetings =>
      occurrences.where((e) => DateUtilsDay.same(e.day, selected)).toList();
  List<MeetingOccurrence> get upcoming => recentOccurrences
      .where(
        (e) =>
            !e.startsAt.isBefore(now()) &&
            e.startsAt.isBefore(now().add(const Duration(days: 91))),
      )
      .toList();
  List<MeetingOccurrence> get pastMeetings => listOccurrences
      .where((e) => e.startsAt.isBefore(now()))
      .toList()
      .reversed
      .toList();
  Future<int> occurrenceId(MeetingOccurrence item) => _operations.run(
    () => item.id == null
        ? store.ensureOccurrence(item.meetingId, item.day)
        : Future.value(item.id!),
  );
  Future<void> save(MeetingDraft draft, {int? id}) => _operations.run(() async {
    await store.saveMeeting(draft, id: id);
    if (!_operations.closed) select(draft.startDay);
  });

  Future<void> close() => _closing ??= _close();
  Future<void> _close() async {
    final pending = _operations.close();
    await _subscription?.cancel();
    await _listSubscription?.cancel();
    await pending;
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(close());
    super.dispose();
  }
}

abstract final class DateUtilsDay {
  static DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);
  static bool same(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class MeetingDetailController extends ChangeNotifier {
  MeetingDetailController(this.store, this.occurrenceId) {
    _subscription = store
        .watchOccurrence(occurrenceId)
        .listen(
          (value) {
            occurrence = value;
            if (!_disposed) notifyListeners();
          },
          onError: (Object value) {
            error = value;
            if (!_disposed) notifyListeners();
          },
        );
  }
  final MeetingStore store;
  final int occurrenceId;
  late final StreamSubscription<MeetingOccurrence?> _subscription;
  MeetingOccurrence? occurrence;
  Object? error;
  bool _disposed = false;
  final _operations = OperationTracker();
  Future<void>? _closing;
  Future<void> setAttendance(bool value) {
    if (_operations.closed) return Future.value();
    return _operations.run(() async {
      try {
        await store.setAttendance(occurrenceId, value);
        error = null;
      } catch (e) {
        error = e;
        if (!_disposed) notifyListeners();
      }
    });
  }

  Future<void> close() => _closing ??= _close();
  Future<void> _close() async {
    final pending = _operations.close();
    await _subscription.cancel();
    await pending;
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(close());
    super.dispose();
  }
}
