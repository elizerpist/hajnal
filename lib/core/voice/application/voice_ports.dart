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

enum VoiceOwnerKind { reflection, meeting, panic }

class VoiceOwner {
  const VoiceOwner.reflection(this.id) : kind = VoiceOwnerKind.reflection;
  const VoiceOwner.meeting(this.id) : kind = VoiceOwnerKind.meeting;
  const VoiceOwner.panic(this.id) : kind = VoiceOwnerKind.panic;
  final VoiceOwnerKind kind;
  final int id;
  @override
  bool operator ==(Object other) =>
      other is VoiceOwner && kind == other.kind && id == other.id;
  @override
  int get hashCode => Object.hash(kind, id);
}

class VoiceMemo {
  const VoiceMemo({
    required this.id,
    required this.owner,
    required this.createdAt,
    required this.duration,
    required this.byteLength,
    this.displayTitle,
  });
  final String id;
  final VoiceOwner owner;
  final DateTime createdAt;
  final Duration duration;
  final int byteLength;
  final String? displayTitle;
}

class VoiceMedia {
  const VoiceMedia(this.duration, this.byteLength);
  final Duration duration;
  final int byteLength;
}

enum VoicePlaybackState { loading, playing, paused, completed, failed }

class VoicePlaybackFrame {
  const VoicePlaybackFrame({
    required this.session,
    required this.position,
    required this.duration,
    required this.state,
    this.seekRevision = 0,
  });
  final int session;
  final int seekRevision;
  final Duration position;
  final Duration? duration;
  final VoicePlaybackState state;
  bool get isPlaying => state == VoicePlaybackState.playing;
  bool get canSeek =>
      duration != null &&
      duration! > Duration.zero &&
      state != VoicePlaybackState.loading &&
      state != VoicePlaybackState.failed;
}

class VoiceAmplitude {
  const VoiceAmplitude(this.attempt, this.decibels);
  final int attempt;
  final double decibels;
}

abstract interface class VoiceAmplitudeSource {
  Stream<VoiceAmplitude> get amplitudes;
}

abstract interface class VoiceStore {
  Stream<List<VoiceMemo>> watchOwner(VoiceOwner owner);
  Future<void> createPendingFor(String id, VoiceOwner owner, DateTime now);
  Future<bool> confirmStarted(String id);
  Future<List<VoiceMemo>> starting();
  Future<List<VoiceMemo>> pending();
  Future<bool> markReady(String id, VoiceMedia media);
  Future<void> discard(String id);
  Future<bool> removeFor(String id, VoiceOwner owner);
  Future<void> renameFor(String id, VoiceOwner owner, String title);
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
  Future<void> play(String id, int session);
  Future<void> pausePlayback(int session);
  Future<void> resumePlayback(int session);
  Future<void> seekPlayback(int session, Duration position, {int revision = 0});
  Future<void> stopPlayback();
  Stream<VoicePlaybackFrame> get playbackFrames;
  Stream<VoiceInterruption> get interruptions;
  Future<void> dispose();
}
