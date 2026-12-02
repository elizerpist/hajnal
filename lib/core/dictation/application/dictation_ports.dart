import 'dart:async';

import '../../voice/application/voice_ports.dart';
import '../../voice/application/voice_diagnostics.dart';
import '../domain/dictation_engine.dart';

enum DictationAvailability { available, unavailable, unknown }

class DictationException implements Exception {
  const DictationException(this.code);
  final DictationError code;
}

class DictationUnavailable extends DictationException {
  const DictationUnavailable(this.availability)
    : super(DictationError.unavailable);
  final DictationAvailability availability;
}

/// Native cleanup failed; another audio operation must not acquire the microphone.
class DictationMicrophoneHeld implements Exception {
  const DictationMicrophoneHeld();
}

abstract interface class DictationRuntime {
  Future<DictationAvailability> availability(DictationEngine engine);
  Future<DictationSession> begin(
    DictationEngine engine,
    int attempt,
    DictationCancellation cancellation,
  );
  Stream<VoiceInterruption> get interruptions;
}

class DictationCancellation {
  final Completer<void> _cancelled = Completer<void>();
  bool get isCancelled => _cancelled.isCompleted;
  Future<void> get whenCancelled => _cancelled.future;
  void cancel() {
    if (!isCancelled) _cancelled.complete();
  }
}

abstract interface class DictationSession {
  Future<String> finish();
  Future<void> cancel();
}
