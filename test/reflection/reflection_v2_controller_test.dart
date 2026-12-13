import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/application/reflection_store.dart';
import '../voice/voice_coordinator_test.dart' show FakeStore, FakePlatform;
import 'reflection_v2_test.dart' show TrackedReflection;

void main() {
  Future<(ReflectionController, TrackedReflection)> open({
    VoiceCoordinator? voice,
  }) async {
    final store = TrackedReflection();
    store.entry = ReflectionEntry(
      id: 1,
      periodId: 1,
      date: DateTime(2026, 11, 5),
      snapshot: const PracticeSnapshot(text: 'Gyakorlat'),
    );
    store.useActive(store.entry.snapshot);
    final c = ReflectionController(store, voice: voice);
    await c.open(1, store.entry.date);
    addTearDown(() async {
      await c.idle;
      c.dispose();
      await store.enabled.close();
    });
    return (c, store);
  }

  test('recording guards the controller direct step path', () async {
    final voice = VoiceCoordinator(FakeStore(), FakePlatform());
    addTearDown(voice.dispose);
    final (c, store) = await open(voice: voice);
    await voice.startFor(const VoiceOwner.reflection(1));
    c.move(2);
    expect(c.step, 0);
    expect(store.finishes, 0);
    await voice.stop();
    c.move(2);
    expect(c.step, 2);
  });
  test(
    'pending navigation cannot start a recording during its draft flush',
    () async {
      final voice = VoiceCoordinator(FakeStore(), FakePlatform());
      addTearDown(voice.dispose);
      final (c, store) = await open(voice: voice);
      final gate = Completer<void>();
      store.gate = gate;
      c.update(c.entry!.copyWith(text: 'Változatlan piszkozat'));
      final navigation = c.navigateTo(2);
      await c.startVoice();
      final recordedDuringNavigation = voice.recording;
      gate.complete();
      store.gate = null;
      await navigation;
      await voice.stop();
      expect(recordedDuringNavigation, isFalse);
      expect(store.entry.text, 'Változatlan piszkozat');
      expect(store.entry.completed, isFalse);
    },
  );
  test(
    'an inflight draft blocks navigation but continues accepting text revisions',
    () async {
      final (c, store) = await open();
      final gate = Completer<void>();
      store.gate = gate;
      c.update(c.entry!.copyWith(text: 'Első'));
      final flush = c.flush();
      c.move(2);
      final stepWhileWriting = c.step;
      c.update(c.entry!.copyWith(text: 'Legutolsó'));
      gate.complete();
      store.gate = null;
      await flush;
      expect(stepWhileWriting, 0);
      expect(store.entry.text, 'Legutolsó');
      expect(store.entry.completed, isFalse);
      c.move(2);
      expect(c.step, 2);
      expect(store.finishes, 0);
    },
  );
}
