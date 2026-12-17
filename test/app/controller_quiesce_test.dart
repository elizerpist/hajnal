import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/app/bootstrap_controller.dart';
import 'package:hajnal/core/theme/application/style_controller.dart';
import 'package:hajnal/core/theme/domain/style_definitions.dart';
import 'package:hajnal/features/app_lock/application/lock_controller.dart';
import 'package:hajnal/features/app_lock/application/biometrics.dart';
import 'package:hajnal/features/app_lock/domain/lock_policy.dart';
import 'package:hajnal/features/panic/application/panic_controller.dart';
import 'package:hajnal/features/practice/application/practice_controller.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/recovery/application/restart_recovery.dart';

import '../app/bootstrap_test.dart' as recovery;
import '../app_lock/lock_controller_test.dart' as lock;
import '../panic/panic_flow_test.dart' as panic;
import '../panic/survival_controller_test.dart' as survival;
import '../practice/practice_controller_test.dart' as practice;
import '../theme/style_controller_test.dart' as style;

class _DelayedStyle extends style.FakeStyleStore {
  final gate = Completer<void>();
  int writes = 0;
  @override
  Future<int> save(StyleDefinitions definitions, int expectedRevision) async {
    writes++;
    await gate.future;
    return super.save(definitions, expectedRevision);
  }
}

class _DelayedLock extends lock.Store {
  _DelayedLock() : super(LockMode.off);
  final gate = Completer<void>();
  int writes = 0;
  @override
  Future<void> setMode(LockMode value, {String? newPin}) async {
    writes++;
    await gate.future;
    await super.setMode(value, newPin: newPin);
  }
}

class _IdleCancelThrows extends lock.Finger {
  @override
  Future<void> cancel() async => throw StateError('no active authentication');
}

class _ActiveFinger extends lock.Finger {
  final started = Completer<void>();
  final result = Completer<BiometricResult>();
  int cancellations = 0;

  @override
  Future<BiometricResult> authenticate() {
    started.complete();
    return result.future;
  }

  @override
  Future<void> cancel() async {
    cancellations++;
    result.complete(BiometricResult.cancelled);
  }
}

class _SlowCancelFinger extends _ActiveFinger {
  final cancellationStarted = Completer<void>();
  final finishCancellation = Completer<void>();

  @override
  Future<void> cancel() async {
    cancellations++;
    if (!cancellationStarted.isCompleted) cancellationStarted.complete();
    await finishCancellation.future;
    if (!result.isCompleted) result.complete(BiometricResult.cancelled);
  }
}

class _DelayedRestart extends panic.FakeRestart {
  final gate = Completer<void>();
  @override
  Future<void> restart(int activePeriodId, DateTime now) async {
    calls++;
    await gate.future;
  }
}

void main() {
  test(
    'closing an idle lock does not request biometric cancellation',
    () async {
      final controller = LockController(
        lock.Store(LockMode.off),
        _IdleCancelThrows(),
        lock.Device(),
      );
      await controller.initialize();
      await controller.close();
      controller.dispose();
    },
  );

  test('closing the lock cancels active biometric authentication', () async {
    final finger = _ActiveFinger();
    final controller = LockController(
      lock.Store(LockMode.biometricOrPin),
      finger,
      lock.Device(),
    );
    await controller.initialize();
    final authentication = controller.submitBiometric();
    await finger.started.future;
    await controller.close();
    expect(await authentication, isFalse);
    expect(finger.cancellations, 1);
    controller.dispose();
  });

  test(
    'close joins biometric cancellation already started on background',
    () async {
      final finger = _SlowCancelFinger();
      final controller = LockController(
        lock.Store(LockMode.biometricOrPin),
        finger,
        lock.Device(),
      );
      await controller.initialize();
      final authentication = controller.submitBiometric();
      await finger.started.future;
      controller.background();
      await finger.cancellationStarted.future;
      final closing = controller.close();
      expect(finger.cancellations, 1);
      finger.finishCancellation.complete();
      await closing;
      await authentication;
      controller.dispose();
    },
  );
  test('bootstrap waits for a started write and rejects new writes', () async {
    final store = recovery.FakeStore()..correctionPending = Completer<void>();
    final c = BootstrapController(store, DateTime.now);
    final write = c.correctStart(1, DateTime(2024));
    var done = false;
    final close = c.close().then((_) => done = true);
    await Future<void>.delayed(Duration.zero);
    expect(done, isFalse);
    expect(await c.initialize(DateTime.now()), isFalse);
    store.correctionPending!.complete();
    await write;
    await close;
    c.dispose();
    await store.controller.close();
  });

  test('practice waits for its write and refuses a late write', () async {
    final store = practice.DelayedStore();
    final c = PracticeController(store);
    const content = PracticeContent(title: 'Saját cím', text: 'Saját gondolat');
    final write = c.add(content, true);
    var done = false;
    final close = c.close().then((_) => done = true);
    await Future<void>.delayed(Duration.zero);
    expect(done, isFalse);
    expect(await c.add(content, true), isFalse);
    expect(store.writes, 1);
    store.gate.complete();
    await write;
    await close;
    c.dispose();
    await store.events.close();
  });

  test('style waits for pending save and refuses later writes', () async {
    final store = _DelayedStyle();
    final c = StyleOwner(store);
    final write = c.save(StyleDefinitions.defaults(), 0);
    var done = false;
    final close = c.close().then((_) => done = true);
    await Future<void>.delayed(Duration.zero);
    expect(done, isFalse);
    await expectLater(c.save(StyleDefinitions.defaults(), 0), throwsStateError);
    expect(store.writes, 1);
    store.gate.complete();
    await write;
    await close;
    c.dispose();
  });

  test('lock waits for secure write and refuses later changes', () async {
    final store = _DelayedLock();
    final c = LockController(store, lock.Finger(), lock.Device());
    await c.initialize();
    final write = c.changeMode(LockMode.pin, newPin: '123456');
    var done = false;
    final close = c.close().then((_) => done = true);
    await Future<void>.delayed(Duration.zero);
    expect(done, isFalse);
    expect(await c.changeMode(LockMode.off), isFalse);
    store.gate.complete();
    await write;
    await close;
    expect(store.writes, 1);
    c.dispose();
  });

  test('panic waits for restart and refuses another after close', () async {
    final store = _DelayedRestart();
    final c = PanicController(
      survival.MemoryPanicStore(),
      RestartRecovery(store, DateTime.now),
      panic.FakeDialer(),
      () => 1,
      DateTime.now,
    );
    final write = c.restart(1);
    var done = false;
    final close = c.close().then((_) => done = true);
    await Future<void>.delayed(Duration.zero);
    expect(done, isFalse);
    expect(await c.restart(1), isFalse);
    store.gate.complete();
    await write;
    await close;
    expect(store.calls, 1);
    c.dispose();
  });
}
