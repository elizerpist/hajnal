import 'reset_marker.dart';

/// Coordinates the durable, restartable reset independently of the UI.
class ResetCoordinator<T extends Object> {
  ResetCoordinator({
    required this.marker,
    required this.quiesce,
    required this.erase,
    required this.reopen,
    required this.closeOpened,
    this.validateFresh,
  });
  final ResetMarker marker;
  final Future<void> Function() quiesce;
  final Future<void> Function() erase;
  final Future<T> Function() reopen;
  final Future<void> Function(T) closeOpened;
  final Future<void> Function(T)? validateFresh;
  Future<T>? _running;
  T? _failedFresh;

  Future<T> _single(Future<T> Function() operation) {
    final active = _running;
    if (active != null) return active;
    final result = operation();
    _running = result;
    return result.whenComplete(() => _running = null);
  }

  Future<T> start() => _single(() async {
    await marker.create();
    return _finish();
  });
  Future<T> resumeOrOpen() =>
      _single(() async => await marker.exists() ? _finish() : reopen());

  Future<T> _finish() async {
    await quiesce();
    await _closeFailedFresh();
    await erase();
    final fresh = await reopen();
    try {
      await validateFresh?.call(fresh);
      await marker.clear();
    } catch (_) {
      _failedFresh = fresh;
      await _closeFailedFresh();
      rethrow;
    }
    return fresh;
  }

  Future<void> _closeFailedFresh() async {
    final fresh = _failedFresh;
    if (fresh == null) return;
    await closeOpened(fresh);
    _failedFresh = null;
  }
}
