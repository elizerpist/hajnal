import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/dictation/application/dictation_coordinator.dart';
import 'package:hajnal/core/dictation/application/dictation_ports.dart';
import 'package:hajnal/core/dictation/application/dictation_settings_store.dart';
import 'package:hajnal/core/dictation/domain/dictation_engine.dart';
import 'package:hajnal/core/voice/application/microphone_lease.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';

class Settings implements DictationSettingsStore {
  DictationEngine engine = DictationEngine.whisperBase;
  @override
  Future<DictationEngine> load() async => engine;
  @override
  Future<void> save(DictationEngine value) async => engine = value;
}

class Session implements DictationSession {
  final result = Completer<String>();
  int stops = 0, cancels = 0;
  bool failCancel = false;
  @override
  Future<String> finish() {
    stops++;
    return result.future;
  }

  @override
  Future<void> cancel() async {
    cancels++;
    if (failCancel) throw StateError('Native microphone did not close');
  }
}

class Runtime implements DictationRuntime {
  final session = Session();
  final started = Completer<void>();
  DictationEngine? engine;
  @override
  Future<DictationAvailability> availability(DictationEngine engine) async =>
      DictationAvailability.available;
  @override
  Stream<VoiceInterruption> get interruptions => const Stream.empty();
  @override
  Future<DictationSession> begin(
    DictationEngine engine,
    int attempt,
    DictationCancellation cancellation,
  ) async {
    this.engine = engine;
    started.complete();
    return session;
  }
}

void main() {
  test('failed native cancellation keeps the microphone reserved', () async {
    final runtime = Runtime();
    final lease = MicrophoneLease();
    final coordinator = DictationCoordinator(Settings(), runtime, lease);
    await coordinator.load();
    await coordinator.start(5);
    runtime.session.failCancel = true;
    await coordinator.cancel();
    expect(lease.tryAcquire(), isNull);
    await coordinator.close();
  });

  test('running attempt snapshots engine and returns one result', () async {
    final settings = Settings();
    final runtime = Runtime();
    final lease = MicrophoneLease();
    final coordinator = DictationCoordinator(settings, runtime, lease);
    await coordinator.load();
    await coordinator.start(42);
    expect(lease.tryAcquire(), isNull);
    await coordinator.select(DictationEngine.whisperSmall);
    final first = coordinator.stop();
    final duplicate = coordinator.stop();
    runtime.session.result.complete('Magyar szöveg');
    final result = await first;
    expect(await duplicate, isNull);
    expect(result?.reflectionId, 42);
    expect(result?.text, 'Magyar szöveg');
    expect(runtime.engine, DictationEngine.whisperBase);
    expect(runtime.session.stops, 1);
    final after = lease.tryAcquire();
    expect(after, isNotNull);
    after!.release();
    await coordinator.close();
  });

  test('cancelled late recognition cannot publish a result', () async {
    final runtime = Runtime();
    final coordinator = DictationCoordinator(
      Settings(),
      runtime,
      MicrophoneLease(),
    );
    await coordinator.load();
    await coordinator.start(5);
    final result = coordinator.stop();
    await coordinator.cancel();
    runtime.session.result.complete('Későn érkező');
    expect(await result, isNull);
    expect(runtime.session.cancels, 1);
    await coordinator.close();
  });
}
