import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/panic/application/survival_controller.dart';
import 'package:hajnal/features/panic/domain/survival_session.dart';
import 'survival_controller_test.dart' show MemoryPanicStore;

class _DelayedStore extends MemoryPanicStore {
  Completer<void>? blocked;
  int active = 0, maximumActive = 0;
  @override
  Future<void> saveSession(SurvivalSession session) async {
    active++;
    if (active > maximumActive) maximumActive = active;
    try {
      await blocked?.future;
      await super.saveSession(session);
    } finally {
      active--;
    }
  }
}

void main() {
  test(
    'checkpoint I/O never holds the displayed station or newer draft',
    () async {
      final store = _DelayedStore();
      final flow = SurvivalController(
        store,
        () => DateTime.utc(2026),
        variant: SurvivalVariant.v2,
      );
      await flow.open();
      await flow.flush();
      store.blocked = Completer<void>();
      final first = flow.navigateTo(SurvivalV2Station.smallStep.storageId);
      expect(flow.station, SurvivalV2Station.smallStep);
      expect(flow.navigationBlocked, isFalse);
      final second = flow.navigateTo(SurvivalV2Station.writing.storageId);
      flow.setTitle('Latest title');
      flow.setNote('Latest draft');
      expect(flow.station, SurvivalV2Station.writing);
      expect(flow.session!.note, 'Latest draft');
      store.blocked!.complete();
      expect(await first, isTrue);
      expect(await second, isTrue);
      await flow.flush();
      expect(store.maximumActive, 1);
      expect(store.saved!.step, SurvivalV2Station.writing.storageId);
      expect(store.saved!.note, 'Latest draft');
      expect(store.saved!.title, 'Latest title');
      expect(store.notes, isEmpty);
      await flow.close();
      flow.dispose();
    },
  );

  test(
    'failed checkpoint retains latest live draft for retry without publication',
    () async {
      final store = _DelayedStore();
      final flow = SurvivalController(
        store,
        () => DateTime.utc(2026),
        variant: SurvivalVariant.v2,
      );
      await flow.open();
      await flow.flush();
      store.blocked = Completer<void>();
      store.failSession = true;
      final transition = flow.navigateTo(SurvivalV2Station.writing.storageId);
      flow.setNote('Keep newer content');
      store.blocked!.complete();
      expect(await transition, isFalse);
      expect(flow.station, SurvivalV2Station.writing);
      expect(flow.session!.note, 'Keep newer content');
      expect(flow.error, isNotNull);
      expect(store.notes, isEmpty);
      store.failSession = false;
      store.blocked = null;
      expect(await flow.flush(), isTrue);
      expect(store.saved!.note, 'Keep newer content');
      await flow.close();
      flow.dispose();
    },
  );
}
