import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/panic/application/panic_controller.dart';
import 'package:hajnal/features/panic/domain/survival_session.dart';
import 'package:hajnal/features/recovery/application/restart_recovery.dart';
import 'panic_flow_test.dart' as fixture;
import 'survival_controller_test.dart' as fixture_store;

class _SlowOpen extends fixture_store.MemoryPanicStore {
  final gate = Completer<void>();
  int saves = 0;
  @override
  Future<SurvivalSession?> loadSession() async {
    await gate.future;
    return null;
  }

  @override
  Future<void> saveSession(SurvivalSession session) async {
    saves++;
  }
}

class _SlowNote extends fixture_store.MemoryPanicStore {
  final gate = Completer<void>();
  int noteWrites = 0;
  @override
  Future<int> saveNote(
    String body,
    DateTime now, {
    String? document,
    int? existingId,
    SurvivalSession? session,
  }) async {
    noteWrites++;
    await gate.future;
    return super.saveNote(
      body,
      now,
      document: document,
      existingId: existingId,
      session: session,
    );
  }
}

class _SlowSession extends fixture_store.MemoryPanicStore {
  final gate = Completer<void>();
  int writes = 0;

  @override
  Future<void> saveSession(SurvivalSession session) async {
    writes++;
    await gate.future;
    await super.saveSession(session);
  }
}

void main() {
  test('panic close waits for the pending session autosave', () async {
    final store = _SlowSession();
    final panic = PanicController(
      store,
      RestartRecovery(fixture.FakeRestart(), DateTime.now),
      fixture.FakeDialer(),
      () => 1,
      DateTime.now,
    );
    final flow = panic.createSurvival();
    await flow.open();
    flow.setNote('Egy saját feljegyzés');
    final writing = flow.flush();
    await Future<void>.delayed(Duration.zero);
    expect(store.writes, 1);
    flow.dispose();
    var done = false;
    final close = panic.close().then((_) => done = true);
    await Future<void>.delayed(Duration.zero);
    expect(done, isFalse);
    store.gate.complete();
    await writing;
    await close;
    expect(store.writes, 1);
    panic.dispose();
  });
  test(
    'panic close waits for disposed flow pending open and stops late saves',
    () async {
      final store = _SlowOpen();
      final panic = PanicController(
        store,
        RestartRecovery(fixture.FakeRestart(), DateTime.now),
        fixture.FakeDialer(),
        () => 1,
        DateTime.now,
      );
      final flow = panic.createSurvival();
      final opening = flow.open();
      flow.dispose();
      var done = false;
      final close = panic.close().then((_) => done = true);
      await Future<void>.delayed(Duration.zero);
      expect(done, isFalse);
      store.gate.complete();
      await opening;
      await close;
      expect(store.saves, 0);
      panic.dispose();
    },
  );

  test(
    'panic close waits for disposed flow note write and blocks another',
    () async {
      final store = _SlowNote();
      final panic = PanicController(
        store,
        RestartRecovery(fixture.FakeRestart(), DateTime.now),
        fixture.FakeDialer(),
        () => 1,
        DateTime.now,
      );
      final flow = panic.createSurvival();
      await flow.open();
      flow.setNote('Egy saját feljegyzés');
      final writing = flow.saveNote();
      await Future<void>.delayed(Duration.zero);
      expect(store.noteWrites, 1);
      flow.dispose();
      var done = false;
      final close = panic.close().then((_) => done = true);
      await Future<void>.delayed(Duration.zero);
      expect(done, isFalse);
      expect(await flow.saveNote(), isFalse);
      store.gate.complete();
      await writing;
      await close;
      expect(store.noteWrites, 1);
      panic.dispose();
    },
  );
}
