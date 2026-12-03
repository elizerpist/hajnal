import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/sponsor/application/contact_actions.dart';
import 'package:hajnal/features/sponsor/application/contact_picker.dart';
import 'package:hajnal/features/sponsor/application/sponsor_controller.dart';
import 'package:hajnal/features/sponsor/application/sponsor_store.dart';
import 'package:hajnal/features/sponsor/presentation/sponsor_backups.dart';

class BackupStore implements SponsorStore {
  final items = <SponsorBackup>[];
  final changes = StreamController<List<SponsorBackup>>.broadcast(sync: true);
  @override
  Stream<SponsorProfile?> watchContact() => Stream.value(null);
  @override
  Stream<List<SponsorTimeWindow>> watchAvailability() => Stream.value([]);
  @override
  Stream<List<SponsorBackup>> watchBackups() => changes.stream;
  @override
  Stream<List<SponsorAppointment>> watchAppointments() => Stream.value([]);
  @override
  Stream<List<SponsorTopic>> watchTopics() => Stream.value([]);
  @override
  Future<int> saveBackup({
    int? id,
    required String name,
    required String phone,
  }) async {
    final index = items.indexWhere((v) => v.id == id);
    final backup = SponsorBackup(id: id ?? 1, name: name, phone: phone);
    if (index < 0) {
      items.add(backup);
    } else {
      items[index] = backup;
    }
    changes.add(List.of(items));
    return backup.id;
  }

  @override
  Future<void> deleteBackup(int id) async {
    items.removeWhere((v) => v.id == id);
    changes.add(List.of(items));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakePicker implements ContactPicker {
  @override
  Future<SelectedContact?> pick() async =>
      const SelectedContact(name: 'Anna', phone: '123');
  @override
  void dispose() {}
}

class FakeActions implements ContactActions {
  final called = <String>[];
  @override
  Future<ContactActionResult> call(String phone) async {
    called.add('tel:$phone');
    return ContactActionResult.opened;
  }

  @override
  Future<ContactActionResult> sms(String phone) async {
    called.add('sms:$phone');
    return ContactActionResult.opened;
  }
}

void main() {
  testWidgets('add from contacts, edit, call and confirm deletion', (
    tester,
  ) async {
    final store = BackupStore();
    final actions = FakeActions();
    final controller = SponsorController(store, actions);
    await tester.pumpWidget(
      MaterialApp(
        home: SponsorBackupsPage(controller: controller, picker: FakePicker()),
      ),
    );
    await tester.tap(find.text('Új kapcsolattartó'));
    await tester.pump();
    await tester.tap(find.text('Névjegyből hozzáadás / frissítés'));
    await tester.pump();
    expect(find.text('Anna'), findsOneWidget);
    await tester.tap(find.text('Mentés'));
    await tester.pumpAndSettle();
    expect(store.items.single.phone, '123');
    await tester.tap(find.text('Anna'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Hívás'));
    await tester.pump();
    expect(actions.called, ['tel:123']);
    await tester.enterText(find.byKey(const Key('backup-phone')), '456');
    await tester.tap(find.text('Mentés'));
    await tester.pumpAndSettle();
    expect(store.items.single.phone, '456');
    await tester.tap(find.text('Anna'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Törlés'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Törlés'));
    await tester.pumpAndSettle();
    expect(store.items, isEmpty);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      await controller.close();
      controller.dispose();
      await store.changes.close();
    });
  });
}
