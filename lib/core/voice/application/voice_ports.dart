import 'dart:async';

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
  Future<List<VoiceMemo>> pending();
  Future<bool> markReady(String id, VoiceMedia media);
  Future<void> discard(String id);
  Future<bool> removeMemo(String id, int reflectionId);
  Future<List<String>> cleanupTasks();
  Future<void> finishCleanup(String id);
}

abstract interface class VoicePlatform {
  Future<bool> requestPermission();
  Future<void> start(String id);
  Future<void> stopRecording();
  Future<VoiceMedia?> inspect(String id, {required bool finalFile});
  Future<void> promote(String id);
  Future<List<String>> stagingIds();
  Future<void> removeStaging(String id);
  Future<void> remove(String id);
  Future<void> play(String id);
  Future<void> pausePlayback();
  Future<void> resumePlayback();
  Future<void> stopPlayback();
  Stream<Duration> get positions;
  Stream<void> get interruptions;
  Stream<void> get playbackFinished;
  Stream<void> get playbackFailures;
  Future<void> dispose();
}
