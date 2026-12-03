import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/sponsor/application/contact_actions.dart';
import 'package:hajnal/features/sponsor/application/contact_picker.dart';
import 'package:hajnal/features/sponsor/application/sponsor_controller.dart';
import 'package:hajnal/features/sponsor/application/sponsor_store.dart';
import 'package:hajnal/features/sponsor/presentation/sponsor_work.dart';

class WorkStore implements SponsorStore {
  final topics = <int, String>{};
  final discussions = <int>[];
  int nextId = 1;
  int createCalls = 0;
  bool activePeriod = false;
  Completer<void>? createGate;

  @override
  Stream<SponsorProfile?> watchContact() => Stream.value(null);
  @override
  Stream<List<SponsorTimeWindow>> watchAvailability() => Stream.value([]);
  @override
  Stream<List<SponsorBackup>> watchBackups() => Stream.value([]);
  @override
  Stream<List<SponsorAppointment>> watchAppointments() => Stream.value([]);
  @override
  Stream<List<SponsorTopic>> watchTopics() => Stream.value([]);

  @override
  Future<int> saveTopic(String title, {int? id}) async {
    if (id == null) {
      createCalls++;
      if (createGate != null) await createGate!.future;
      id = nextId++;
    }
    topics[id] = title;
    return id;
  }

  @override
  Future<void> discussTopic(int id, String takeaway, String? document) async {
    discussions.add(id);
    if (!activePeriod) throw StateError('Nincs aktív időszak.');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class WorkPicker implements ContactPicker {
  @override
  Future<SelectedContact?> pick() async => null;
  @override
  void dispose() {}
}

class WorkActions implements ContactActions {
  @override
  Future<ContactActionResult> call(String phone) async =>
      ContactActionResult.opened;
  @override
  Future<ContactActionResult> sms(String phone) async =>
      ContactActionResult.opened;
}

void main() {
  testWidgets('retrying a direct takeaway keeps the created topic identity', (
    tester,
  ) async {
    final store = WorkStore();
    final controller = SponsorController(store, WorkActions());
    await tester.pumpWidget(
      MaterialApp(home: SponsorTakeawayEditor(controller: controller)),
    );
    await tester.enterText(find.byType(TextField).first, 'Egy téma');
    final approve = find.widgetWithText(FilledButton, 'Átbeszélve');
    await tester.ensureVisible(approve);
    await tester.tap(approve);
    await tester.pumpAndSettle();
    expect(store.createCalls, 1);
    expect(store.topics, {1: 'Egy téma'});
    expect(store.discussions, [1]);
    expect(find.textContaining('aktív időszak szükséges'), findsOneWidget);

    store.activePeriod = true;
    await tester.tap(approve);
    await tester.pumpAndSettle();
    expect(store.createCalls, 1);
    expect(store.topics, {1: 'Egy téma'});
    expect(store.discussions, [1, 1]);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => controller.close());
    controller.dispose();
  });

  testWidgets(
    'submitting and tapping save during one write creates one topic',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = WorkStore()..createGate = Completer<void>();
      final controller = SponsorController(store, WorkActions());
      await tester.pumpWidget(
        MaterialApp(
          home: SponsorWorkPage(controller: controller, picker: WorkPicker()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Új téma'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Új téma'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Csak egyszer');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(store.createCalls, 1);

      final save = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.check),
      );
      save.onPressed?.call();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(store.createCalls, 1);

      store.createGate!.complete();
      await tester.pumpAndSettle();
      expect(store.topics.values, ['Csak egyszer']);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() => controller.close());
      controller.dispose();
    },
  );
}
