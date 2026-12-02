import 'dart:async';
import 'voice_ports.dart';

/// A native start is successful only after both independent signals arrive.
class VoiceStartGate {
  final _result = Completer<VoiceStartResult>();
  bool _acknowledged = false, _recording = false;
  bool timedOut = false;
  Future<void>? _nativeStart;

  void track(Future<void> start) => _nativeStart = start;
  Future<void> settled({Duration timeout = const Duration(seconds: 15)}) async {
    await _nativeStart?.timeout(timeout);
  }

  void acknowledge() {
    _acknowledged = true;
    _confirm();
  }

  void nativeRecord() {
    _recording = true;
    _confirm();
  }

  void nativeError() => _fail(VoiceStartResult.nativeError);
  void nativeStop() => _fail(VoiceStartResult.nativeStop);
  void cancel() => _fail(VoiceStartResult.cancelled);
  void _confirm() {
    if (_acknowledged && _recording && !_result.isCompleted) {
      _result.complete(VoiceStartResult.confirmed);
    }
  }

  void _fail(VoiceStartResult failure) {
    if (!_result.isCompleted) _result.complete(failure);
  }

  Future<VoiceStartResult> result(Duration timeout) => _result.future.timeout(
    timeout,
    onTimeout: () {
      timedOut = true;
      _fail(VoiceStartResult.timeout);
      return VoiceStartResult.timeout;
    },
  );
}
