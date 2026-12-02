import 'dart:async';
import 'voice_diagnostics.dart';

enum VoiceStartResult {
  confirmed,
  nativeError,
  nativeStop,
  timeout,
  focusDenied,
  cancelled,
}

enum VoiceStopResult { expected, missing, unexpected }

class VoiceInterruption {
  const VoiceInterruption(this.attempt, this.reason);
  final int attempt;
  final VoiceOutcome reason;
}

class VoiceMemo {
  const VoiceMemo({
    required this.id,
    required this.reflectionId,
    required this.createdAt,
    required this.duration,
    required this.byteLength,
  });
  final String id;
  final int reflectionId;
  final DateTime createdAt;
  final Duration duration;
  final int byteLength;
}

class VoiceMedia {
  const VoiceMedia(this.duration, this.byteLength);
  final Duration duration;
  final int byteLength;
}

abstract interface class VoiceStore {
  Stream<List<VoiceMemo>> watchReady(int reflectionId);
  Future<void> createPending(String id, int reflectionId, DateTime now);
  Future<bool> confirmStarted(String id);
  Future<List<VoiceMemo>> starting();
  Future<List<VoiceMemo>> pending();
  Future<bool> markReady(String id, VoiceMedia media);
  Future<void> discard(String id);
  Future<bool> removeMemo(String id, int reflectionId);
  Future<List<String>> cleanupTasks();
  Future<void> finishCleanup(String id);
}

abstract interface class VoicePlatform {
  Future<void> copyDiagnostics(String snapshot);
  Future<bool> requestPermission();
  Future<VoiceStartResult> start(String id, int attempt);
  Future<VoiceStopResult> stopRecording();
  Future<VoiceMedia?> inspect(
    String id, {
    required bool finalFile,
    int attempt = 0,
  });
  Future<void> promote(String id);
  Future<List<String>> stagingIds();
  Future<void> removeStaging(String id);
  Future<void> remove(String id);
  Future<void> play(String id);
  Future<void> pausePlayback();
  Future<void> resumePlayback();
  Future<void> stopPlayback();
  Stream<Duration> get positions;
  Stream<VoiceInterruption> get interruptions;
  Stream<void> get playbackFinished;
  Stream<void> get playbackFailures;
  Future<void> dispose();
}
