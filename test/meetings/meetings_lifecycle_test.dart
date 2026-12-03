import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:hajnal/features/meetings/presentation/meeting_detail.dart';
import 'package:hajnal/app/application_lifecycle.dart';
import 'package:hajnal/core/editor/domain/editor_document.dart';
import 'package:hajnal/features/meetings/application/meeting_memory_controller.dart';
import 'package:hajnal/features/meetings/application/meeting_store.dart';
import 'package:hajnal/features/meetings/application/meetings_controller.dart';

class BlockingMeetings implements MeetingStore {
  final opening = Completer<void>();
  final attendance = Completer<void>();
  final openingEntered = Completer<void>();
  final attendanceEntered = Completer<void>();
  final occurrenceSaving = Completer<void>();
  final occurrenceEntered = Completer<void>();
  final saving = Completer<void>();
  final savingEntered = Completer<void>();
  final occurrence = MeetingOccurrence(
    id: 1,
    meetingId: 1,
    day: DateTime(2024),
    startMinute: 600,
    endMinute: 660,
    meeting: MeetingDraft(
      name: 'A',
      startDay: DateTime(2024),
      startMinute: 600,
      endMinute: 660,
    ),
  );
  @override
  Stream<List<MeetingOccurrence>> watchRange(DateTime start, DateTime end) =>
      const Stream.empty();
  @override
  Stream<MeetingOccurrence?> watchOccurrence(int id) => const Stream.empty();
  @override
  Future<int> ensureOccurrence(int meetingId, DateTime day) async {
    occurrenceEntered.complete();
    await occurrenceSaving.future;
    return 1;
  }

  @override
  Future<int> ensureMemory(int occurrenceId) async {
    openingEntered.complete();
    await opening.future;
    return 7;
  }

  @override
  Future<MeetingOccurrence> getOccurrence(int id) async => occurrence;
  @override
  Future<int> saveMemory(
    int occurrenceId,
    String text,
    String? document, {
    required int expectedMemoryId,
  }) async {
    savingEntered.complete();
    await saving.future;
    return expectedMemoryId;
  }

  @override
  Future<void> setAttendance(int occurrenceId, bool attended) async {
    attendanceEntered.complete();
    await attendance.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('reset waits for meeting memory open and pending autosave', () async {
    final store = BlockingMeetings();
    final memory = MeetingMemoryController(store, 1, null);
    final lifecycle = ApplicationLifecycle();
    var servicesClosed = false;
    lifecycle.closeServices = () async {
      servicesClosed = true;
    };
    unawaited(memory.open());
    await store.openingEntered.future;
    memory.update(EditorDocument.open(null, 'szöveg'));
    lifecycle.trackRoute(memory.close());
    final reset = lifecycle.close();
    await Future<void>.delayed(Duration.zero);
    expect(servicesClosed, isFalse);
    store.opening.complete();
    await store.savingEntered.future;
    expect(servicesClosed, isFalse);
    store.saving.complete();
    await reset;
    expect(servicesClosed, isTrue);
    memory.dispose();
  });

  test('detail close drains attendance before services close', () async {
    final store = BlockingMeetings();
    final controller = MeetingDetailController(store, 1);
    final lifecycle = ApplicationLifecycle();
    var servicesClosed = false;
    lifecycle.closeServices = () async {
      servicesClosed = true;
    };
    final writing = controller.setAttendance(true);
    await store.attendanceEntered.future;
    lifecycle.trackRoute(controller.close());
    final reset = lifecycle.close();
    await Future<void>.delayed(Duration.zero);
    expect(servicesClosed, isFalse);
    store.attendance.complete();
    await writing;
    await reset;
    expect(servicesClosed, isTrue);
    controller.dispose();
  });
  testWidgets(
    'disposing the nested memory route registers its unfinished close',
    (tester) async {
      final store = BlockingMeetings();
      final lifecycle = ApplicationLifecycle();
      var servicesClosed = false;
      lifecycle.closeServices = () async {
        servicesClosed = true;
      };
      await tester.pumpWidget(
        MaterialApp(
          home: MeetingMemoryPage(
            store: store,
            occurrenceId: 1,
            voice: null,
            trackRoute: lifecycle.trackRoute,
          ),
        ),
      );
      await store.openingEntered.future;
      await tester.pumpWidget(const SizedBox.shrink());
      final reset = lifecycle.close();
      await tester.pump();
      expect(servicesClosed, isFalse);
      store.opening.complete();
      await tester.runAsync(() => reset);
      expect(servicesClosed, isTrue);
    },
  );
  test('meeting list close waits for an occurrence being created', () async {
    final store = BlockingMeetings();
    final controller = MeetingsController(store);
    final occurrence = MeetingOccurrence(
      meetingId: 1,
      meeting: store.occurrence.meeting,
      day: DateTime(2024),
      startMinute: 600,
      endMinute: 660,
    );
    final pending = controller.occurrenceId(occurrence);
    await store.occurrenceEntered.future;
    var closed = false;
    final closing = controller.close().then((_) => closed = true);
    await Future<void>.delayed(Duration.zero);
    expect(closed, isFalse);
    store.occurrenceSaving.complete();
    expect(await pending, 1);
    await closing;
    expect(closed, isTrue);
    await expectLater(controller.occurrenceId(occurrence), throwsStateError);
    controller.dispose();
  });
}
