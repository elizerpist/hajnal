import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/features/panic/application/survival_controller.dart';
import 'package:hajnal/features/panic/domain/survival_session.dart';
import '../voice/voice_coordinator_test.dart' show FakePlatform, FakeStore;
import 'survival_controller_test.dart' show MemoryPanicStore;

class _DelayedStore extends MemoryPanicStore {
  Completer<void>? blocked;
  @override
  Future<void> saveSession(SurvivalSession session) async {
    await blocked?.future;
    await super.saveSession(session);
  }
}

class _RetryStore extends MemoryPanicStore {
  int attempts = 0;
  @override
  Future<SurvivalSession?> loadSession() async {
    if (++attempts == 1) throw StateError('synthetic load failure');
    return super.loadSession();
  }
}

class _CancellationVoiceStore extends FakeStore {
  _CancellationVoiceStore() {
    memos = StreamController<List<VoiceMemo>>(
      onCancel: () {
        cancelling.complete();
        return released.future;
      },
    );
  }
  final cancelling = Completer<void>(), released = Completer<void>();
  late final StreamController<List<VoiceMemo>> memos;
  @override
  Stream<List<VoiceMemo>> watchOwner(VoiceOwner owner) => memos.stream;
}

void main() {
  test(
    'failed close retains the draft and owner until retry succeeds',
    () async {
      final store = MemoryPanicStore();
      var detached = 0;
      final flow = SurvivalController(
        store,
        () => DateTime.utc(2026),
        variant: SurvivalVariant.v2,
        onClosed: (_) => detached++,
      );
      addTearDown(() async {
        store.failSession = false;
        await flow.close();
        flow.dispose();
      });
      await flow.open();
      expect(await flow.flush(), isTrue);
      flow.setNote('Recoverable final draft');
      store.failSession = true;
      await expectLater(flow.close(), throwsStateError);
      expect(flow.session!.note, 'Recoverable final draft');
      expect(store.saved!.note, isEmpty);
      expect(flow.error, isA<StateError>());
      expect(detached, 0);
      store.failSession = false;
      await flow.close();
      expect(store.saved!.note, 'Recoverable final draft');
      expect(flow.error, isNull);
      expect(detached, 1);
      await flow.close();
      expect(detached, 1);
    },
  );
  test(
    'close awaits its memo subscription cancellation before teardown',
    () async {
      final memos = _CancellationVoiceStore();
      final voice = VoiceCoordinator(memos, FakePlatform());
      final store = MemoryPanicStore()
        ..saved = SurvivalSession(
          startedAt: DateTime.utc(2026),
          step: 2,
          draftNoteId: 1,
        );
      final flow = SurvivalController(
        store,
        () => DateTime.utc(2026),
        variant: SurvivalVariant.v2,
        voice: voice,
      );
      addTearDown(() async {
        if (!memos.released.isCompleted) memos.released.complete();
        await flow.close();
        flow.dispose();
        await voice.close();
        await memos.memos.close();
      });
      await flow.open();
      var closed = false;
      final closing = flow.close().then((_) => closed = true);
      await memos.cancelling.future;
      await Future<void>.delayed(Duration.zero);
      expect(
        closed,
        isFalse,
        reason: 'Store teardown must wait for stream cleanup',
      );
      memos.released.complete();
      await closing;
      expect(closed, isTrue);
    },
  );
  test(
    'failed load can retry while successful repeated open is idempotent',
    () async {
      final store = _RetryStore();
      final flow = SurvivalController(store, () => DateTime.utc(2026));
      await flow.open();
      expect(flow.error, isNotNull);
      await flow.open();
      expect(flow.error, isNull);
      expect(flow.session, isNotNull);
      await flow.open();
      expect(store.attempts, 2);
      await flow.close();
      flow.dispose();
    },
  );
  test(
    'checkpoint advances presentation immediately and serializes the latest draft',
    () async {
      final store = _DelayedStore();
      final flow = SurvivalController(
        store,
        () => DateTime.utc(2026),
        variant: SurvivalVariant.v2,
      );
      await flow.open();
      await flow.flush();
      flow.setNote('not published');
      store.blocked = Completer<void>();
      final transition = flow.navigateTo(1);
      expect(flow.navigationBlocked, isFalse);
      expect(flow.session!.step, 1);
      final next = flow.navigateTo(2);
      flow.setNote('latest not published');
      expect(flow.session!.step, 2);
      store.blocked!.complete();
      expect(await transition, isTrue);
      expect(await next, isTrue);
      expect(store.saved!.note, 'latest not published');
      expect(store.saved!.step, 2);
      expect(store.notes, isEmpty);
      expect(await flow.navigateTo(2), isTrue);
      expect(await flow.navigateTo(3), isFalse);
      expect(await flow.navigateTo(1), isTrue);
      expect(store.notes, isEmpty);
      await flow.close();
      flow.dispose();
    },
  );

  test(
    'failed checkpoint keeps live draft and displayed station for retry',
    () async {
      final store = MemoryPanicStore();
      final flow = SurvivalController(
        store,
        () => DateTime.utc(2026),
        variant: SurvivalVariant.v2,
      );
      await flow.open();
      await flow.navigateTo(1);
      await flow.navigateTo(2);
      flow.setNote('keep');
      store.failSession = true;
      expect(await flow.navigateTo(1), isFalse);
      expect(flow.session!.step, 1);
      expect(flow.session!.note, 'keep');
      expect(flow.error, isNotNull);
      store.failSession = false;
      expect(await flow.flush(), isTrue);
      expect(store.saved!.step, 1);
      expect(store.saved!.note, 'keep');
      await flow.close();
      flow.dispose();
    },
  );
  test(
    'semantic order preserves every old storage ID and writing owner',
    () async {
      expect(SurvivalV2Station.ordered.map((s) => s.storageId), [
        0,
        4,
        1,
        2,
        3,
        5,
      ]);
      final old = SurvivalSession(
        startedAt: DateTime.utc(2026),
        step: 2,
        note: 'kept draft',
        title: 'Kept title',
        draftNoteId: 31,
        noteRevision: 7,
        routeToken: 'original-lease',
        localDate: '2026-01-01',
      );
      final store = MemoryPanicStore()
        ..saved = SurvivalSession.fromJson(old.toJson());
      final flow = SurvivalController(
        store,
        () => DateTime.utc(2026),
        variant: SurvivalVariant.v2,
      );
      await flow.open();
      expect(flow.station, SurvivalV2Station.writing);
      expect(flow.station.position, 3);
      expect(await flow.moveV2(1), isFalse);
      expect(flow.session!.savedNoteId, isNull);
      expect(store.notes, isEmpty);
      expect(await flow.moveV2(-1), isTrue);
      expect(flow.station, SurvivalV2Station.smallStep);
      expect(await flow.moveV2(-1), isTrue);
      expect(flow.station, SurvivalV2Station.breathe);
      expect(await flow.moveV2(1), isTrue);
      expect(await flow.moveV2(1), isTrue);
      expect(await flow.skipWrite(), isTrue);
      expect(flow.station, SurvivalV2Station.feeling);
      expect(flow.session!.note, old.note);
      expect(flow.session!.title, old.title);
      expect(flow.session!.draftNoteId, old.draftNoteId);
      expect(flow.session!.noteRevision, old.noteRevision);
      expect(flow.session!.routeToken, old.routeToken);
      expect(await flow.moveV2(1), isFalse);
      expect(
        await flow.navigateTo(SurvivalV2Station.connect.storageId),
        isFalse,
      );
      expect(flow.session!.reassessment, Reassessment.none);
      expect(await flow.answerV2(Reassessment.stronger), isFalse);
      expect(await flow.answerV2(Reassessment.stillHard), isTrue);
      expect(flow.station, SurvivalV2Station.connect);
      expect(await flow.moveV2(-1), isTrue);
      expect(flow.station, SurvivalV2Station.feeling);
      expect(store.notes, isEmpty);
      expect(await flow.answerV2(Reassessment.relieved), isTrue);
      expect(flow.complete, isTrue);
      await flow.close();
      flow.dispose();
    },
  );

  test(
    'empty writing swipe uses safe skip while content requires explicit choice',
    () async {
      final store = MemoryPanicStore()
        ..saved = SurvivalSession(startedAt: DateTime.utc(2026), step: 2);
      final flow = SurvivalController(
        store,
        () => DateTime.utc(2026),
        variant: SurvivalVariant.v2,
      );
      await flow.open();
      expect(await flow.moveV2(1), isTrue);
      expect(flow.station, SurvivalV2Station.feeling);
      expect(store.notes, isEmpty);
      await flow.close();
      flow.dispose();
    },
  );
}
