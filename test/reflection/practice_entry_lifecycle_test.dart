import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/app/application_lifecycle.dart';
import 'package:hajnal/features/reflection/application/practice_entry_controller.dart';

class _DelayedPracticeStore implements PracticeEntryStore {
  PracticeEntry entry = PracticeEntry(
    id: 8,
    periodId: 2,
    date: DateTime(2026, 12, 16),
    cardId: 3,
    cardText: 'Synthetic snapshot',
    answer: 'applied',
    note: 'Original',
  );
  Completer<void>? gate;
  final started = Completer<void>();
  bool fail = false, closed = false;
  int writes = 0;
  @override
  Future<PracticeEntry> openById(int id) async => entry;
  @override
  Future<void> saveDraft(PracticeEntry value) async {
    expect(closed, isFalse, reason: 'Writes cannot outlive service teardown');
    writes++;
    if (!started.isCompleted) started.complete();
    await gate?.future;
    if (fail) throw StateError('Synthetic storage failure');
    expect(closed, isFalse);
    entry = value;
  }

  @override
  Future<void> save(PracticeEntry value) => saveDraft(value);
  @override
  Future<void> rename(int id, String title) async =>
      throw UnsupportedError('Not used by lifecycle control');
  @override
  Future<void> delete(int id) async =>
      throw UnsupportedError('Not used by lifecycle control');
}

void main() {
  test(
    'tracked practice teardown drains a pending draft before services close',
    () async {
      final store = _DelayedPracticeStore()..gate = Completer<void>();
      final controller = PracticeEntryController(store);
      await controller.openById(store.entry.id);
      controller.update(controller.entry!.copyWith(note: 'Latest draft'));
      final flushing = controller.flush();
      await store.started.future;
      final lifecycle = ApplicationLifecycle()
        ..closeServices = () async => store.closed = true;
      lifecycle.trackRoute(controller.close());
      var closed = false;
      final closing = lifecycle.close().then((_) => closed = true);
      controller.update(controller.entry!.copyWith(note: 'Too late'));
      expect(await controller.save(), isFalse);
      await Future<void>.delayed(Duration.zero);
      expect(closed, isFalse);
      expect(store.closed, isFalse);
      expect(store.writes, 1);
      expect(controller.entry!.note, 'Latest draft');
      store.gate!.complete();
      expect(await flushing, isTrue);
      await closing;
      expect(store.closed, isTrue);
      expect(store.entry.note, 'Latest draft');
      expect(store.writes, 1);
      controller.dispose();
    },
  );

  test(
    'failed final practice flush is surfaced before closing services',
    () async {
      final store = _DelayedPracticeStore()..fail = true;
      final controller = PracticeEntryController(store);
      await controller.openById(store.entry.id);
      controller.update(controller.entry!.copyWith(note: 'Recoverable draft'));
      final lifecycle = ApplicationLifecycle()
        ..closeServices = () async => store.closed = true;
      lifecycle.trackRoute(controller.close());
      await expectLater(lifecycle.close(), throwsStateError);
      expect(store.closed, isFalse);
      expect(controller.error, isA<StateError>());
      expect(controller.entry!.note, 'Recoverable draft');
      expect(store.entry.note, 'Original');
      store.fail = false;
      await controller.close();
      expect(store.entry.note, 'Recoverable draft');
      expect(controller.error, isNull);
      controller.dispose();
    },
  );
}
