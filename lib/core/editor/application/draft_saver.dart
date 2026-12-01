import 'dart:async';

/// Coalesces rapid revisions while preserving a single ordered write path.
class DraftSaver<T> {
  DraftSaver(this._write, {this.onError, this.onSaved});
  final Future<void> Function(T) _write;
  final void Function(Object)? onError;
  final void Function()? onSaved;
  Timer? _timer;
  T? _latest;
  int _revision = 0;
  bool _dirty = false;
  Future<bool>? _running;

  void schedule(T value) {
    _latest = value;
    _revision++;
    _dirty = true;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 350), () => unawaited(flush()));
  }

  Future<bool> flush() {
    _timer?.cancel();
    final running = _running;
    if (running != null) {
      return running.then((saved) => !saved || !_dirty ? saved : flush());
    }
    final result = _drain();
    _running = result;
    result.whenComplete(() => _running = null);
    return result;
  }

  Future<bool> _drain() async {
    while (_dirty) {
      final revision = _revision;
      try {
        await _write(_latest as T);
      } catch (error) {
        onError?.call(error);
        return false;
      }
      if (revision == _revision) _dirty = false;
      onSaved?.call();
    }
    return true;
  }

  void dispose() {
    _timer?.cancel();
  }
}
