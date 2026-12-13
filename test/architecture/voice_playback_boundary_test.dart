import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'voice playback is session tagged and seek remains in the audio port',
    () {
      final port = File(
        'lib/core/voice/application/voice_ports.dart',
      ).readAsStringSync();
      expect(port, contains('class VoicePlaybackFrame'));
      expect(port, contains('Stream<VoicePlaybackFrame> get playbackFrames'));
      expect(port, contains('seekPlayback('));
      for (final forbidden in [
        'Stream<Duration> get positions',
        'Stream<void> get playbackFinished',
        'Stream<void> get playbackFailures',
      ]) {
        expect(port, isNot(contains(forbidden)), reason: forbidden);
      }
      final coordinator = File(
        'lib/core/voice/application/voice_coordinator.dart',
      ).readAsStringSync();
      expect(coordinator, contains('frame.session != _playbackSession'));
      for (final forbidden in [
        'BuildContext',
        'package:just_audio',
        'dart:io',
      ]) {
        expect(coordinator, isNot(contains(forbidden)), reason: forbidden);
      }
      final presentation = File(
        'lib/core/voice/presentation/voice_seek_track.dart',
      ).readAsStringSync();
      expect(
        presentation,
        contains('ValueListenableBuilder<VoicePlaybackFrame?>'),
      );
      for (final forbidden in [
        'package:just_audio',
        'MethodChannel',
        'dart:io',
        'Timer.periodic',
      ]) {
        expect(presentation, isNot(contains(forbidden)), reason: forbidden);
      }
      final platform = File(
        'lib/core/voice/data/voice_platform.dart',
      ).readAsStringSync();
      expect(platform, contains('final probe = AudioPlayer('));
      expect(platform, contains('await probe.setFilePath('));
      expect(platform, contains('position: player.position'));
      expect(platform, contains('duration: player.duration'));
      expect(platform, contains('request != _loadGeneration'));
      expect(platform, contains('_playbackSession != session'));
      for (final source in Directory(
        'lib/core/voice/application',
      ).listSync().whereType<File>()) {
        final text = source.readAsStringSync();
        for (final forbidden in [
          'dart:io',
          'package:just_audio',
          '/data/',
          'BuildContext',
          'package:flutter/material.dart',
        ]) {
          expect(
            text,
            isNot(contains(forbidden)),
            reason: '${source.path}: $forbidden',
          );
        }
      }
      for (final source in Directory(
        'lib/core/voice/presentation',
      ).listSync().whereType<File>()) {
        final text = source.readAsStringSync();
        for (final forbidden in [
          'dart:io',
          '/data/',
          'MethodChannel(',
          'AudioPlayer(',
          'VoiceCoordinator(',
        ]) {
          expect(
            text,
            isNot(contains(forbidden)),
            reason: '${source.path}: $forbidden',
          );
        }
      }
    },
  );
}
