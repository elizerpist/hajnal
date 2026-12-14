import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/core/voice/presentation/voice_recording_waveform.dart';
import 'voice_coordinator_test.dart' show FakePlatform, FakeStore;

class AmplitudePlatform extends FakePlatform implements VoiceAmplitudeSource {
  final samples = StreamController<VoiceAmplitude>.broadcast();
  int attempt = 0;
  @override
  Future<VoiceStartResult> start(String id, int attempt) {
    this.attempt = attempt;
    return super.start(id, attempt);
  }

  @override
  Stream<VoiceAmplitude> get amplitudes => samples.stream;
}

void main() {
  testWidgets(
    'recording without levels is idle and live levels repaint only for one window',
    (tester) async {
      final platform = AmplitudePlatform();
      final voice = VoiceCoordinator(FakeStore(), platform);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(child: VoiceRecordingWaveform(voice: voice)),
          ),
        ),
      );
      await tester.runAsync(
        () => voice.startFor(const VoiceOwner.reflection(1)),
      );
      await tester.pumpAndSettle();
      expect(voice.recording, isTrue);
      expect(tester.binding.hasScheduledFrame, isFalse);
      platform.samples.add(VoiceAmplitude(platform.attempt, -80));
      await tester.pumpAndSettle();
      expect(tester.binding.hasScheduledFrame, isFalse);
      platform.samples.add(VoiceAmplitude(platform.attempt, -12));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isFalse);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 90)),
      );
      platform.samples.add(VoiceAmplitude(platform.attempt, -6));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.runAsync(voice.stop);
      await tester.pumpAndSettle();
      expect(tester.binding.hasScheduledFrame, isFalse);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(voice.close);
      await platform.samples.close();
    },
  );

  testWidgets(
    'silence, voice, silence drift; stop/restart and interruption clear',
    (tester) async {
      final platform = AmplitudePlatform();
      final voice = VoiceCoordinator(FakeStore(), platform);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(child: VoiceRecordingWaveform(voice: voice)),
          ),
        ),
      );
      expect(
        find.byKey(const Key('voice-recording-waveform-paint')),
        findsNothing,
      );
      await tester.runAsync(
        () => voice.startFor(const VoiceOwner.reflection(1)),
      );
      await tester.pump();
      final attempt = platform.attempt;
      var screenNotifications = 0;
      voice.addListener(() => screenNotifications++);
      platform.samples.add(VoiceAmplitude(attempt, -80));
      await tester.pump();
      expect(voice.recordingLevels.bars, isEmpty);
      platform.samples.add(VoiceAmplitude(attempt, -12));
      await tester.pump();
      expect(voice.recordingLevels.bars, hasLength(1));
      final paint = tester.widget<CustomPaint>(
        find.byKey(const Key('voice-recording-waveform-paint')),
      );
      expect(paint.painter, isNotNull);
      expect(screenNotifications, 0);
      if (Platform.environment['HAJNAL_CAPTURE_V5_VOICE'] == '1') {
        for (final db in [-30.0, -6.0, -24.0, -18.0]) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 90)),
          );
          platform.samples.add(VoiceAmplitude(attempt, db));
          await tester.pump();
        }
        await tester.pump(const Duration(milliseconds: 100));
        await tester.runAsync(() async {
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find
                .ancestor(
                  of: find.byKey(const Key('voice-recording-waveform-paint')),
                  matching: find.byType(RepaintBoundary),
                )
                .first,
          );
          final image = await boundary.toImage(pixelRatio: 3);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(
            'evidence/napi-reflexio-v5/voice-waveform.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
      platform.samples.add(VoiceAmplitude(attempt, -80));
      await tester.pump(const Duration(milliseconds: 100));
      expect(voice.recordingLevels.bars, isNotEmpty);
      await tester.runAsync(voice.stop);
      await tester.pump();
      expect(
        find.byKey(const Key('voice-recording-waveform-paint')),
        findsNothing,
      );
      expect(voice.recordingLevels.bars, isEmpty);
      await tester.runAsync(
        () => voice.startFor(const VoiceOwner.reflection(1)),
      );
      await tester.pump();
      platform.samples.add(VoiceAmplitude(attempt, -4));
      await tester.pump();
      expect(voice.recordingLevels.bars, isEmpty);
      platform.samples.add(VoiceAmplitude(platform.attempt, -4));
      await tester.pump();
      expect(voice.recordingLevels.bars, hasLength(1));
      await tester.runAsync(voice.interrupt);
      await tester.pump();
      expect(
        find.byKey(const Key('voice-recording-waveform-paint')),
        findsNothing,
      );
      expect(voice.recordingLevels.bars, isEmpty);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(voice.close);
      await platform.samples.close();
    },
  );
}
