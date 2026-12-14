import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/core/voice/presentation/voice_seek_track.dart';
import 'voice_coordinator_test.dart' show FakePlatform, FakeStore;
import 'voice_playback_test.dart' show HeldSeekPlatform;

class HeldPausePlatform extends FakePlatform {
  final entered = Completer<void>();
  final gate = Completer<void>();
  @override
  Future<void> pausePlayback(int session) async {
    if (!entered.isCompleted) {
      entered.complete();
      await gate.future;
    }
    await super.pausePlayback(session);
  }
}

Future<({VoiceCoordinator voice, Rect rect})> mountTrack(
  WidgetTester tester,
  FakePlatform platform,
) async {
  platform.media = const VoiceMedia(Duration(seconds: 90), 20);
  final voice = VoiceCoordinator(FakeStore(), platform);
  final hitbox = GlobalKey();
  await voice.play('a' * 32);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 320,
            child: VoiceSeekTrack(
              voice: voice,
              hitboxKey: hitbox,
              disabled: false,
            ),
          ),
        ),
      ),
    ),
  );
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(voice.close);
  });
  return (voice: voice, rect: tester.getRect(find.byKey(hitbox)));
}

Offset at(Rect rect, double fraction) =>
    Offset(rect.left + rect.width * fraction, rect.center.dy);
double progress(WidgetTester tester) => tester
    .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
    .value!;

void main() {
  testWidgets(
    'a declined coordinator drag never previews or falls through to tap seek',
    (tester) async {
      final platform = FakePlatform();
      final fixture = await mountTrack(tester, platform);
      final external = fixture.voice.beginSeekDrag(
        fixture.voice.playback.value!.session,
      )!;
      await tester.pump();
      final pointer = await tester.startGesture(at(fixture.rect, .2));
      await pointer.moveTo(at(fixture.rect, .8));
      await tester.pump();
      expect(progress(tester), 0);
      await pointer.up();
      await tester.pumpAndSettle();
      expect(platform.seeks, isEmpty);
      expect(platform.resumes, 0);
      await fixture.voice.finishSeekDrag(external, null);
      expect(platform.resumes, 1);
    },
  );

  for (final cancel in [false, true]) {
    testWidgets(
      'pending drop rejects new pointer ${cancel ? 'cancel' : 'drop'}; fresh drag still owns playback',
      (tester) async {
        final platform = HeldSeekPlatform();
        final fixture = await mountTrack(tester, platform);
        addTearDown(() {
          if (!platform.gate.isCompleted) platform.gate.complete();
        });
        final first = await tester.startGesture(at(fixture.rect, .2));
        await first.moveTo(at(fixture.rect, .4));
        await first.up();
        await tester.pump();
        await platform.entered.future;
        expect(fixture.voice.isPlaying, isFalse);
        final second = await tester.startGesture(at(fixture.rect, .2));
        await second.moveTo(at(fixture.rect, .8));
        await tester.pump();
        expect(progress(tester), closeTo(.4, .001));
        platform.gate.complete();
        await tester.pumpAndSettle();
        expect(platform.resumes, 1);
        await second.moveTo(at(fixture.rect, .9));
        await tester.pump();
        expect(progress(tester), closeTo(.4, .001));
        if (cancel) {
          await second.cancel();
        } else {
          await second.up();
        }
        await tester.pumpAndSettle();
        expect(platform.seeks, hasLength(1));
        final fresh = await tester.startGesture(at(fixture.rect, .1));
        await fresh.moveTo(at(fixture.rect, .7));
        await tester.pump();
        expect(progress(tester), closeTo(.7, .001));
        expect(fixture.voice.isPlaying, isFalse);
        await fresh.cancel();
        await tester.pumpAndSettle();
        expect(platform.seeks, hasLength(1));
        expect(platform.resumes, 2);
      },
    );
  }

  testWidgets('pending cancel pause rejects another preview and seek', (
    tester,
  ) async {
    final platform = HeldPausePlatform();
    final fixture = await mountTrack(tester, platform);
    addTearDown(() {
      if (!platform.gate.isCompleted) platform.gate.complete();
    });
    final first = await tester.startGesture(at(fixture.rect, .2));
    await first.moveTo(at(fixture.rect, .4));
    await tester.pump();
    await platform.entered.future;
    await first.cancel();
    await tester.pump();
    final second = await tester.startGesture(at(fixture.rect, .2));
    await second.moveTo(at(fixture.rect, .8));
    await tester.pump();
    expect(progress(tester), 0);
    platform.gate.complete();
    await tester.pumpAndSettle();
    await second.up();
    await tester.pumpAndSettle();
    expect(platform.seeks, isEmpty);
    expect(platform.resumes, 1);
  });

  testWidgets('removing controls during cancel handoff cannot restart audio', (
    tester,
  ) async {
    final platform = HeldPausePlatform();
    final fixture = await mountTrack(tester, platform);
    addTearDown(() {
      if (!platform.gate.isCompleted) platform.gate.complete();
    });
    final pointer = await tester.startGesture(at(fixture.rect, .2));
    await pointer.moveTo(at(fixture.rect, .7));
    await tester.pump();
    await platform.entered.future;
    await pointer.cancel();
    await tester.pumpWidget(const SizedBox());
    platform.gate.complete();
    await tester.pumpAndSettle();
    expect(platform.resumes, 0);
    expect(platform.seeks, isEmpty);
    expect(fixture.voice.isPlaying, isFalse);
  });

  testWidgets('new memo stays usable while prior memo handoff waits', (
    tester,
  ) async {
    final platform = HeldSeekPlatform();
    final fixture = await mountTrack(tester, platform);
    addTearDown(() {
      if (!platform.gate.isCompleted) platform.gate.complete();
    });
    final first = await tester.startGesture(at(fixture.rect, .2));
    await first.moveTo(at(fixture.rect, .4));
    await first.up();
    await tester.pump();
    await platform.entered.future;
    await tester.runAsync(() => fixture.voice.play('b' * 32));
    await tester.pumpAndSettle();
    final bSession = fixture.voice.playback.value!.session;
    final second = await tester.startGesture(at(fixture.rect, .2));
    await second.moveTo(at(fixture.rect, .8));
    await tester.pump();
    expect(progress(tester), closeTo(.8, .001));
    platform.gate.complete();
    await tester.pumpAndSettle();
    expect(progress(tester), closeTo(.8, .001));
    expect(platform.resumes, 0);
    await second.cancel();
    await tester.pumpAndSettle();
    expect(platform.seeks, isEmpty);
    expect(platform.resumes, 1);
    expect(fixture.voice.playback.value!.session, bSession);
    expect(fixture.voice.playingId, 'b' * 32);
  });
}
