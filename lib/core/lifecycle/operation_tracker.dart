import 'dart:async';

/// Stops accepting work and waits for every operation already admitted.
class OperationTracker {
  bool _closed = false;
  bool get closed => _closed;
  final _pending = <Future<void>>{};

  Future<T> run<T>(Future<T> Function() action) async {
    if (_closed) throw StateError('Operation owner is closed');
    final completed = Completer<void>();
    _pending.add(completed.future);
    try {
      return await action();
    } finally {
      _pending.remove(completed.future);
      completed.complete();
    }
  }

  Future<void> drain() => Future.wait(List.of(_pending)).then((_) {});

  Future<void> close() {
    _closed = true;
    return drain();
  }
}
