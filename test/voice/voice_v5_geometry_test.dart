import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/core/voice/application/voice_diagnostics.dart';
import 'package:hajnal/core/voice/presentation/voice_seek_track.dart';
import 'voice_coordinator_test.dart' show FakePlatform, FakeStore;

void main() {
  testWidgets(
    'long-file elapsed digit transitions keep track and hitbox fixed',
    (tester) async {
      final platform = FakePlatform()
        ..media = const VoiceMedia(Duration(hours: 2), 20);
      final diagnostics = VoiceDiagnostics(enabled: true);
      final voice = VoiceCoordinator(
        FakeStore(),
        platform,
        diagnostics: diagnostics,
      );
      final hitbox = GlobalKey();
      await voice.play('a' * 32);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 350,
              child: VoiceSeekTrack(
                voice: voice,
                hitboxKey: hitbox,
                disabled: false,
              ),
            ),
          ),
        ),
      );
      final before = tester.getRect(find.byKey(hitbox));
      for (final second in [9, 59, 60, 599, 600, 3599, 3600, 5999, 6000]) {
        platform.emitFrame(
          position: Duration(seconds: second),
          duration: const Duration(hours: 2),
        );
        await tester.pump();
        await tester.pump();
        expect(
          tester.getRect(find.byKey(hitbox)),
          before,
          reason: 'elapsed=$second',
        );
        final rendered = diagnostics.snapshot.lastWhere(
          (row) => row.event == VoiceEvent.renderFrame,
        );
        expect(rendered.originX, before.left);
        expect(rendered.trackWidth, before.width);
        expect(
          rendered.fillEndX,
          closeTo(before.left + before.width * second / 7200, .01),
        );
      }
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(voice.close);
    },
  );

  testWidgets('playing drag pauses on win and cancel resumes without a seek', (
    tester,
  ) async {
    final platform = FakePlatform()
      ..media = const VoiceMedia(Duration(seconds: 90), 20);
    final voice = VoiceCoordinator(FakeStore(), platform);
    final hitbox = GlobalKey();
    await voice.play('a' * 32);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 350,
            child: VoiceSeekTrack(
              voice: voice,
              hitboxKey: hitbox,
              disabled: false,
            ),
          ),
        ),
      ),
    );
    final rect = tester.getRect(find.byKey(hitbox));
    final gesture = await tester.startGesture(
      Offset(rect.left + 5, rect.center.dy),
    );
    await gesture.moveTo(rect.center);
    await tester.pump();
    expect(platform.pauses, 1);
    expect(platform.seeks, isEmpty);
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(platform.resumes, 1);
    expect(platform.seeks, isEmpty);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(voice.close);
  });
}
