import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/world_preparation_coordinator.dart';

void main() {
  test('usable publication belongs to the current ticket only', () async {
    final owner = WorldPreparationCoordinator<String, int>();
    final first = Completer<int>();
    late void Function(int) publishOld;
    final oldRequest = owner.request('one', (usable) {
      publishOld = usable;
      return first.future;
    });
    publishOld(1);
    expect(owner.status, WorldPreparationStatus.usable);
    expect(owner.value, 1);
    final second = Completer<int>();
    final nextRequest = owner.request('two', (_) => second.future);
    publishOld(99);
    expect(owner.value, 1);
    expect(owner.status, WorldPreparationStatus.loading);
    first.complete(3);
    second.complete(4);
    expect(await oldRequest, isNull);
    expect(await nextRequest, 4);
  });
  test(
    'deduplicates requests and rejects stale completion after revision or theme changes',
    () async {
      final owner = WorldPreparationCoordinator<String, int>();
      final old = Completer<int>();
      var calls = 0;
      Future<int> load(void Function(int) usable) {
        calls++;
        return old.future;
      }

      final first = owner.request('revision-1/classic', load);
      expect(
        identical(first, owner.request('revision-1/classic', load)),
        isTrue,
      );
      expect(calls, 1);
      final next = Completer<int>();
      final newer = owner.request('revision-2/dusk', (_) => next.future);
      old.complete(1);
      expect(await first, isNull);
      expect(owner.status, WorldPreparationStatus.loading);
      next.complete(2);
      expect(await newer, 2);
      expect(owner.value, 2);
      expect(owner.status, WorldPreparationStatus.complete);
    },
  );
  test(
    'exit prevents pending request publication and error is explicit',
    () async {
      final owner = WorldPreparationCoordinator<String, int>();
      final pending = Completer<int>();
      final request = owner.request('world', (_) => pending.future);
      owner.cancel();
      pending.complete(3);
      expect(await request, isNull);
      expect(owner.value, isNull);
      final failure = owner.request(
        'new',
        (_) => Future<int>.error(StateError('bad')),
      );
      expect(await failure, isNull);
      expect(owner.status, WorldPreparationStatus.error);
    },
  );
  test(
    'complete waits for remaining resources and ignores stale tickets',
    () async {
      final owner = WorldPreparationCoordinator<String, int>();
      final result = await owner.request('one', (usable) async {
        usable(1);
        return 2;
      }, completeOnReturn: false);
      expect(result, 2);
      expect(owner.status, WorldPreparationStatus.usable);
      final next = owner.request('two', (usable) async {
        usable(3);
        return 4;
      }, completeOnReturn: false);
      owner.complete('one');
      expect(owner.status, isNot(WorldPreparationStatus.complete));
      await next;
      owner.complete('two');
      expect(owner.status, WorldPreparationStatus.complete);
    },
  );
}
