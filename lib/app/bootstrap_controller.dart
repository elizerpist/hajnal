import 'dart:async';
import 'package:flutter/foundation.dart';
import '../core/lifecycle/operation_tracker.dart';
import '../features/dashboard/application/day_tracker.dart';
import '../features/recovery/application/recovery_store.dart';
import '../features/recovery/application/initialize_recovery.dart';
import '../features/recovery/application/correct_recovery_start.dart';

class BootstrapController extends ChangeNotifier {
  BootstrapController(this._store, this._now) : tracker = DayTracker(_now) {
    retry();
  }
  final RecoveryStore _store;
  final DateTime Function() _now;
  final DayTracker tracker;
  StreamSubscription<ActiveRecovery?>? _subscription;
  final _operations = OperationTracker();
  ActiveRecovery? _active;
  Object? _error;
  Object? _saveError;
  bool _loading = true;
  bool _saving = false;
  DateTime? get startDate => _active?.startDate;
  ActiveRecovery? get activePeriod => _active;
  Object? get error => _error;
  Object? get saveError => _saveError;
  bool get loading => _loading;
  bool get saving => _saving;

  Future<void> waitUntilReady() async {
    if (_loading) {
      final done = Completer<void>();
      void listener() {
        if (!_loading && !done.isCompleted) done.complete();
      }

      addListener(listener);
      try {
        listener();
        await done.future.timeout(const Duration(seconds: 15));
      } finally {
        removeListener(listener);
      }
    }
    if (_error != null) {
      throw StateError('Initial recovery load failed: $_error');
    }
  }

  void retry() {
    if (_operations.closed) return;
    final previous = _subscription;
    if (previous != null) unawaited(_operations.run(previous.cancel));
    _loading = true;
    _error = null;
    notifyListeners();
    _subscription = _store.watchStart().listen(
      (period) {
        if (_operations.closed) return;
        _active = period;
        tracker.setStart(period?.startDate);
        _loading = false;
        _error = null;
        notifyListeners();
      },
      onError: (Object e) {
        if (_operations.closed) return;
        _loading = false;
        _error = e;
        notifyListeners();
      },
    );
  }

  Future<bool> initialize(DateTime date) =>
      _save(() => InitializeRecovery(_store)(date, _now()));

  Future<bool> correctStart(int id, DateTime date) =>
      _save(() => CorrectRecoveryStart(_store)(id, date, _now()));

  Future<bool> _save(Future<void> Function() action) async {
    if (_saving || _operations.closed) return false;
    return _operations.run(() async {
      _saving = true;
      _saveError = null;
      notifyListeners();
      try {
        await action();
        return true;
      } catch (e) {
        _saveError = e;
        if (!_operations.closed) notifyListeners();
        return false;
      } finally {
        _saving = false;
        if (!_operations.closed) notifyListeners();
      }
    });
  }

  Future<void> close() async {
    final pending = _operations.close();
    tracker.pause();
    await _subscription?.cancel();
    await pending;
  }

  @override
  void dispose() {
    unawaited(close());
    tracker.dispose();
    super.dispose();
  }
}
