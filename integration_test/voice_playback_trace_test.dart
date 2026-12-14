import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrintDone;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/core/voice/application/voice_diagnostics.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/core/voice/data/voice_platform.dart';
import 'package:hajnal/core/voice/presentation/voice_memos.dart';

import '../test/voice/voice_coordinator_test.dart' show FakeStore;

// Generated 90 s, 8 kHz mono PCM tone; no recording, bundled or private audio.
Uint8List _knownTone({int seconds = 90}) {
  final samples = seconds * 8000;
  final bytes = Uint8List(44 + samples * 2);
  final data = ByteData.sublistView(bytes);
  void text(int offset, String value) =>
      bytes.setRange(offset, offset + value.length, value.codeUnits);
  text(0, 'RIFF');
  data.setUint32(4, bytes.length - 8, Endian.little);
  text(8, 'WAVEfmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 1, Endian.little);
  data.setUint32(24, 8000, Endian.little);
  data.setUint32(28, 16000, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  text(36, 'data');
  data.setUint32(40, samples * 2, Endian.little);
  for (var index = 0; index < samples; index++) {
    data.setInt16(
      44 + index * 2,
      (500 * math.sin(index * 2 * math.pi * 440 / 8000)).round(),
      Endian.little,
    );
  }
  return bytes;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('known audio native, coordinator and rendered playback trace', (
    tester,
  ) async {
    final support = await getApplicationSupportDirectory();
    final root = await support.createTemp('synthetic-voice-control-');
    final store = FakeStore();
    final diagnostics = VoiceDiagnostics(enabled: true, capacity: 2048);
    final platform = MobileVoicePlatform(root, diagnostics: diagnostics);
    final voice = VoiceCoordinator(store, platform, diagnostics: diagnostics);
    final trace = <String>[
      'HAJNAL_VOICE_PLAYBACK_SYNTHETIC_V1',
      'source_sha=${const String.fromEnvironment('HAJNAL_BUILD_SHA', defaultValue: 'local')}',
      'runtime=${Platform.operatingSystem} physical_device_claim=false',
      'fixture=generated_pcm_tone duration_ms=90000 sample_rate=8000 mono=true',
      'memo=A session=S1 source_load=probe',
    ];
    const memo = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
    final files = await Directory('${root.path}/voice').create(recursive: true);
    final bytes = _knownTone();
    // The production filename is .m4a; the native decoder sniffs the WAV header.
    await File('${files.path}/$memo.m4a').writeAsBytes(bytes, flush: true);
    final media = await platform.inspect(memo, finalFile: true);
    expect(media, isNotNull);
    expect(media!.duration.inMilliseconds, closeTo(90000, 50));
    store.ready[memo] = VoiceMemo(
      id: memo,
      owner: const VoiceOwner.reflection(1),
      createdAt: DateTime.utc(2026),
      duration: media.duration,
      byteLength: bytes.length,
    );
    Duration nativePosition = Duration.zero;
    String nativeState = 'unavailable_v142_port';
    Duration? loadedDuration = media.duration;
    final dynamic platformApi = platform;
    StreamSubscription<dynamic> native;
    // One harness runs unchanged on v142 and V4, without modifying either app.
    try {
      native = (platformApi.playbackFrames as Stream<dynamic>).listen((
        dynamic frame,
      ) {
        nativePosition = frame.position as Duration;
        loadedDuration = frame.duration as Duration?;
        nativeState = (frame.state as Enum).name;
      });
    } on NoSuchMethodError {
      native = (platformApi.positions as Stream<Duration>).listen((value) {
        nativePosition = value;
      });
    }
    Duration coordinatorPosition() {
      final dynamic api = voice;
      try {
        return api.playback.value.position as Duration;
      } on NoSuchMethodError {
        return api.position.value as Duration;
      }
    }

    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: Scaffold(
          body: VoiceMemosPanel(
            voice: voice,
            owner: const VoiceOwner.reflection(1),
            compact: true,
            saving: false,
            start: () async {},
            stop: () async {},
            play: voice.play,
            remove: (_) async => false,
            recover: () async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    var passed = false;
    try {
      trace.add('memo=A session=S1 source_load=play explicit_seek=false');
      await tester.runAsync(() => voice.play(memo));
      var previousNative = 0, previousCoordinator = 0, previousRender = 0;
      for (var sample = 0; sample < 16; sample++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 500)),
        );
        await tester.pump();
        final coordinator = coordinatorPosition().inMilliseconds;
        final raw = nativePosition.inMilliseconds;
        final slider = find.byType(Slider);
        final rendered = slider.evaluate().isNotEmpty
            ? tester.widget<Slider>(slider).value.round()
            : ((tester
                              .widget<LinearProgressIndicator>(
                                find.byType(LinearProgressIndicator),
                              )
                              .value ??
                          0) *
                      media.duration.inMilliseconds)
                  .round();
        trace.add(
          'memo=A session=S1 sample=$sample state=$nativeState playing=${voice.isPlaying} duration_ms=${loadedDuration?.inMilliseconds ?? -1} native_ms=$raw coordinator_ms=$coordinator rendered_ms=$rendered explicit_seek=false',
        );
        expect(raw, greaterThanOrEqualTo(previousNative));
        expect(coordinator, greaterThanOrEqualTo(previousCoordinator));
        expect(rendered, greaterThanOrEqualTo(previousRender));
        expect(coordinator, closeTo(raw, 250));
        expect(rendered, closeTo(coordinator, 250));
        previousNative = raw;
        previousCoordinator = coordinator;
        previousRender = rendered;
      }
      expect(previousNative, greaterThan(6000));
      await tester.runAsync(() => voice.play(memo));
      await tester.pump();
      final paused = coordinatorPosition();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 700)),
      );
      await tester.pump();
      expect(voice.isPlaying, isFalse);
      expect(
        coordinatorPosition().inMilliseconds,
        closeTo(paused.inMilliseconds, 100),
      );
      if (const bool.fromEnvironment('HAJNAL_V4_EXPECT_SEEK')) {
        final dynamic api = voice;
        final int session = api.playback.value.session as int;
        await tester.runAsync(() async {
          await api.seek(const Duration(seconds: 27), session: session);
        });
        await tester.pump();
        expect(voice.isPlaying, isFalse);
        expect(coordinatorPosition().inMilliseconds, closeTo(27000, 100));
        trace.add(
          'memo=A session=S1 explicit_seek=true target_ms=27000 playing=false native_ms=${nativePosition.inMilliseconds} coordinator_ms=${coordinatorPosition().inMilliseconds}',
        );
        await tester.runAsync(() => voice.play(memo));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 700)),
        );
        await tester.pump();
        expect(coordinatorPosition().inMilliseconds, greaterThan(27000));
        trace.add(
          'memo=A session=S1 state=resume position_ms=${coordinatorPosition().inMilliseconds}',
        );
        // A real pointer drop on the same short source, while playing.
        final track = find.byKey(const Key('voice-playback-track'));
        final rect = tester.getRect(track);
        final drag = await tester.startGesture(
          Offset(rect.left + rect.width * .2, rect.center.dy),
        );
        await drag.moveTo(Offset(rect.left + rect.width * .4, rect.center.dy));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)),
        );
        await tester.pump();
        expect(voice.isPlaying, isFalse);
        await drag.moveTo(Offset(rect.left + rect.width * .6, rect.center.dy));
        await drag.up();
        for (var index = 0; index < 12; index++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
          await tester.pump();
        }
        expect(voice.isPlaying, isTrue);
        expect(
          coordinatorPosition().inMilliseconds,
          inInclusiveRange(53500, 56500),
        );
        trace.add(
          'fixture=short operation=drop target_ms=54000 state=confirmed_resume',
        );

        // The long fixture crosses 9:59 -> 10:00 using the native clock.
        const longMemo = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
        await File(
          '${files.path}/$longMemo.m4a',
        ).writeAsBytes(_knownTone(seconds: 601), flush: true);
        final longMedia = await platform.inspect(longMemo, finalFile: true);
        expect(longMedia, isNotNull);
        store.ready[longMemo] = VoiceMemo(
          id: longMemo,
          owner: const VoiceOwner.reflection(1),
          createdAt: DateTime.utc(2026),
          duration: longMedia!.duration,
          byteLength: 44 + 601 * 16000,
        );
        // FakeStore emits one snapshot; remount only the synthetic panel to expose B.
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          MaterialApp(
            theme: hajnalTheme(),
            home: Scaffold(
              body: VoiceMemosPanel(
                voice: voice,
                owner: const VoiceOwner.reflection(1),
                compact: true,
                saving: false,
                start: () async {},
                stop: () async {},
                play: voice.play,
                remove: (_) async => false,
                recover: () async {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() => voice.play(longMemo));
        await tester.pump();
        final dynamic current = voice;
        final int longSession = current.playback.value.session as int;
        await tester.runAsync(() async {
          await current.seek(
            const Duration(milliseconds: 599500),
            session: longSession,
          );
        });
        await tester.pump();
        final longRect = tester.getRect(
          find.byKey(const Key('voice-playback-track')),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 1100)),
        );
        await tester.pump();
        expect(
          tester.getRect(find.byKey(const Key('voice-playback-track'))),
          longRect,
        );
        trace.add(
          'fixture=long duration_ms=601000 digit_transition=9:59_to_10:00 geometry_stable=true',
        );
      }
      passed = true;
    } finally {
      trace.addAll(diagnostics.copySnapshot().split('\n'));
      if (passed) {
        trace.add(
          'result=pass backward_jump_reproduced=false original_phone_cause=unproven',
        );
      }
      final output = await getExternalStorageDirectory();
      await File(
        '${output!.path}/voice-v4-trace.txt',
      ).writeAsString('${trace.join('\n')}\n', flush: true);
      for (final line in trace) {
        debugPrint(line);
      }
      // The throttled Android log must finish before the test app is removed.
      await tester.runAsync(() => debugPrintDone);
      await tester.pumpWidget(const SizedBox());
      await native.cancel();
      await tester.runAsync(voice.close);
      await root.delete(recursive: true);
    }
  });
}
