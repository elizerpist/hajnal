import 'dart:ui' show SemanticsAction;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/domain/style_roles.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/core/voice/presentation/voice_memos.dart';
import 'voice_coordinator_test.dart' show FakePlatform, FakeStore;
import 'voice_playback_test.dart' show HeldSeekPlatform;

void main() {
  testWidgets(
    'switching memo cancels an active drag despite the shared hitbox key',
    (tester) async {
      final platform = FakePlatform()
        ..media = const VoiceMedia(Duration(seconds: 90), 20);
      final store = FakeStore();
      const a = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
      const b = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
      for (final id in [a, b]) {
        store.ready[id] = VoiceMemo(
          id: id,
          owner: const VoiceOwner.reflection(1),
          createdAt: DateTime.utc(2026),
          duration: const Duration(seconds: 90),
          byteLength: 20,
        );
      }
      final voice = VoiceCoordinator(store, platform);
      addTearDown(() => tester.runAsync(voice.close));
      final hitbox = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 300,
                child: VoiceMemosPanel(
                  voice: voice,
                  owner: const VoiceOwner.reflection(1),
                  compact: true,
                  seekTrackKey: hitbox,
                  saving: false,
                  start: () async {},
                  stop: () async {},
                  play: voice.play,
                  remove: (_) async => false,
                  recover: () async {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(() => voice.play(a));
      await tester.pumpAndSettle();
      final aSession = voice.playback.value!.session;
      final aRect = tester.getRect(find.byKey(hitbox));
      final drag = await tester.startGesture(
        Offset(aRect.left + aRect.width * .2, aRect.center.dy),
      );
      await drag.moveTo(Offset(aRect.left + aRect.width * .7, aRect.center.dy));
      await tester.pump();
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value,
        closeTo(.7, .001),
      );
      expect(platform.seeks, isEmpty);

      // Keep A's pointer down while the same hitbox GlobalKey moves to B.
      await tester.runAsync(() => voice.play(b));
      await tester.pumpAndSettle();
      final bSession = voice.playback.value!.session;
      expect(bSession, isNot(aSession));
      final bRect = tester.getRect(find.byKey(hitbox));
      await drag.moveTo(Offset(bRect.left + bRect.width * .8, bRect.center.dy));
      await drag.up();
      await tester.pumpAndSettle();

      expect(platform.seeks, isEmpty);
      expect(voice.playingId, b);
      expect(voice.playback.value!.session, bSession);
      expect(voice.playback.value!.position, Duration.zero);
      expect(tester.takeException(), isNull);

      // Only a new pointer on B may commit a seek for B's source session.
      await tester.tapAt(bRect.center);
      await tester.pumpAndSettle();
      expect(platform.seeks, hasLength(1));
      expect(platform.seeks.single.inMilliseconds, closeTo(45000, 50));
      expect(voice.playback.value!.session, bSession);
      expect(voice.playingId, b);
      expect(tester.takeException(), isNull);

      // A held pointer must not retain ownership of B's next cancellation.
      final resumesBeforeCancel = platform.resumes;
      final bDrag = await tester.startGesture(
        Offset(bRect.left + bRect.width * .2, bRect.center.dy),
      );
      await bDrag.moveTo(
        Offset(bRect.left + bRect.width * .8, bRect.center.dy),
      );
      await tester.pump();
      await bDrag.cancel();
      await tester.pumpAndSettle();
      expect(platform.seeks, hasLength(1));
      expect(platform.resumes, resumesBeforeCancel + 1);
      expect(voice.playingId, b);
      expect(voice.playback.value!.session, bSession);
      expect(voice.isPlaying, isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('a prior seek acknowledgement preserves a newer drag preview', (
    tester,
  ) async {
    final platform = HeldSeekPlatform()
      ..media = const VoiceMedia(Duration(seconds: 90), 20);
    final store = FakeStore();
    const id = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
    store.ready[id] = VoiceMemo(
      id: id,
      owner: const VoiceOwner.reflection(1),
      createdAt: DateTime.utc(2026),
      duration: const Duration(seconds: 90),
      byteLength: 20,
    );
    final voice = VoiceCoordinator(store, platform);
    final hitbox = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 300,
              child: VoiceMemosPanel(
                voice: voice,
                owner: const VoiceOwner.reflection(1),
                compact: true,
                seekTrackKey: hitbox,
                saving: false,
                start: () async {},
                stop: () async {},
                play: voice.play,
                remove: (_) async => false,
                recover: () async {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(() => voice.play(id));
    await tester.runAsync(() => voice.play(id));
    await tester.pumpAndSettle();
    final rect = tester.getRect(find.byKey(hitbox));
    await tester.tapAt(rect.center);
    await tester.pump();
    await platform.entered.future;
    final drag = await tester.startGesture(
      Offset(rect.left + rect.width * .2, rect.center.dy),
    );
    await drag.moveTo(Offset(rect.left + rect.width * .8, rect.center.dy));
    await tester.pump();
    final preview = tester
        .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
        .value!;
    expect(preview, greaterThan(2 / 3));
    platform.gate.complete();
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      preview,
    );
    await drag.up();
    await tester.pumpAndSettle();
    expect(platform.seeks, hasLength(2));
    expect(platform.seeks.last.inMilliseconds, closeTo(preview * 90000, 50));
    expect(voice.isPlaying, isFalse);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(voice.close);
  });
  testWidgets(
    'track tap and drag use its own width with one final seek and no resume',
    (tester) async {
      final platform = FakePlatform();
      final store = FakeStore();
      final voice = VoiceCoordinator(store, platform);
      const id = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
      store.ready[id] = VoiceMemo(
        id: id,
        owner: const VoiceOwner.reflection(1),
        createdAt: DateTime.utc(2026),
        // Deliberately different from native duration; never divide by this.
        duration: const Duration(seconds: 8),
        byteLength: 256,
      );
      final hitbox = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 300,
                child: VoiceMemosPanel(
                  voice: voice,
                  owner: const VoiceOwner.reflection(1),
                  compact: true,
                  seekTrackKey: hitbox,
                  saving: false,
                  start: () async {},
                  stop: () async {},
                  play: voice.play,
                  remove: (_) async => false,
                  recover: () async {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(() => voice.play(id));
      platform.emitFrame(duration: const Duration(seconds: 90));
      await tester.pump();
      await tester.runAsync(() => voice.play(id));
      await tester.pumpAndSettle();
      final progress = find.byType(LinearProgressIndicator);
      expect(voice.playback.value!.duration, const Duration(seconds: 90));
      final rect = tester.getRect(find.byKey(hitbox));
      await tester.tapAt(rect.center);
      await tester.pumpAndSettle();
      expect(platform.seeks, hasLength(1));
      expect(platform.seeks.single.inMilliseconds, closeTo(45000, 50));
      expect(voice.isPlaying, isFalse);
      expect(platform.resumes, 0);
      final gesture = await tester.startGesture(
        Offset(rect.left + rect.width * .2, rect.center.dy),
      );
      await gesture.moveTo(Offset(rect.left + rect.width * .5, rect.center.dy));
      await tester.pump();
      expect(platform.seeks, hasLength(1));
      expect(
        tester.widget<LinearProgressIndicator>(progress).value,
        closeTo(.5, .001),
      );
      await gesture.moveTo(Offset(rect.right + 200, rect.center.dy));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(platform.seeks, hasLength(2));
      expect(platform.seeks.last, const Duration(seconds: 90));
      expect(voice.isPlaying, isFalse);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(voice.close);
    },
  );

  testWidgets(
    'unknown duration disables seek and normal shared cards retain gradient',
    (tester) async {
      final platform = FakePlatform();
      final store = FakeStore();
      const id = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
      store.ready[id] = VoiceMemo(
        id: id,
        owner: const VoiceOwner.reflection(1),
        createdAt: DateTime.utc(2026),
        duration: const Duration(seconds: 24),
        byteLength: 20,
      );
      final voice = VoiceCoordinator(store, platform);
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: Scaffold(
            body: VoiceMemosPanel(
              voice: voice,
              owner: const VoiceOwner.reflection(1),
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
      final container = tester.widget<Container>(
        find.byKey(const Key('voice-memo-card')),
      );
      final style = HajnalStyle.of(
        tester.element(find.byType(VoiceMemosPanel)),
      );
      expect(container.decoration, style.voiceMemoCard());
      expect((container.decoration! as BoxDecoration).gradient, isNotNull);
      expect(style.card(CardRole.small).gradient, isNull);
      await tester.runAsync(() => voice.play(id));
      platform.emitFrame(position: const Duration(seconds: 7), duration: null);
      await tester.pumpAndSettle();
      final track = find.byKey(const Key('voice-playback-track'));
      expect(tester.widget<Semantics>(track).properties.onIncrease, isNull);
      expect(tester.widget<Semantics>(track).properties.onDecrease, isNull);
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value,
        0,
      );
      await tester.tap(track);
      await tester.pumpAndSettle();
      expect(platform.seeks, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(voice.close);
    },
  );

  testWidgets(
    'seek exposes screen-reader adjustment without starting paused audio',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final platform = FakePlatform();
      final store = FakeStore();
      const id = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
      store.ready[id] = VoiceMemo(
        id: id,
        owner: const VoiceOwner.reflection(1),
        createdAt: DateTime.utc(2026),
        duration: const Duration(seconds: 90),
        byteLength: 20,
      );
      final voice = VoiceCoordinator(store, platform);
      await tester.pumpWidget(
        MaterialApp(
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
      await tester.runAsync(() => voice.play(id));
      await tester.runAsync(() => voice.play(id));
      await tester.pumpAndSettle();
      final node = tester.getSemantics(
        find.byKey(const Key('voice-playback-track')),
      );
      expect(
        node.getSemanticsData().hasAction(SemanticsAction.increase),
        isTrue,
      );
      node.owner!.performAction(node.id, SemanticsAction.increase);
      await tester.pumpAndSettle();
      expect(platform.seeks, hasLength(1));
      expect(voice.isPlaying, isFalse);
      await tester.pumpWidget(const SizedBox());
      semantics.dispose();
      await tester.runAsync(voice.close);
    },
  );
}
