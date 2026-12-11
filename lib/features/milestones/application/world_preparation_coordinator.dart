import 'dart:async';

enum WorldPreparationStatus { shell, loading, usable, complete, error }

/// Coordinates a single revision/theme preparation and suppresses stale work.
class WorldPreparationCoordinator<K, T> {
  WorldPreparationStatus _status = WorldPreparationStatus.shell;
  T? _value;
  Object? _error;
  WorldPreparationStatus get status => _status;
  T? get value => _value;
  Object? get error => _error;
  K? _key;
  int _generation = 0;
  Future<T?>? _pending;

  Future<T?> request(
    K key,
    Future<T> Function(void Function(T) usable) prepare, {
    bool completeOnReturn = true,
  }) {
    if (_pending != null && _key == key) return _pending!;
    final generation = ++_generation;
    _key = key;
    _status = WorldPreparationStatus.loading;
    _error = null;
    final result = Completer<T?>();
    _pending = result.future;
    Future<T>.sync(
      () => prepare((value) {
        if (generation != _generation) return;
        _value = value;
        _status = WorldPreparationStatus.usable;
      }),
    ).then(
      (prepared) {
        if (generation != _generation) {
          result.complete(null);
          return;
        }
        _value = prepared;
        _status = completeOnReturn
            ? WorldPreparationStatus.complete
            : WorldPreparationStatus.usable;
        result.complete(prepared);
      },
      onError: (Object failure, StackTrace stack) {
        if (generation == _generation) {
          _error = failure;
          _status = WorldPreparationStatus.error;
        }
        result.complete(null);
      },
    );
    return result.future;
  }

  void complete(K key) {
    if (_key == key && _status == WorldPreparationStatus.usable) {
      _status = WorldPreparationStatus.complete;
    }
  }

  void fail(K key, Object error) {
    if (_key == key) {
      _error = error;
      _status = WorldPreparationStatus.error;
    }
  }

  void cancel() {
    _generation++;
    _key = null;
    _pending = null;
    _value = null;
    _status = WorldPreparationStatus.shell;
    _error = null;
  }
}
