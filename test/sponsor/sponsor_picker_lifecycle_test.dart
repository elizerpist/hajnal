import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/platform/contact_picker.dart';
import 'package:hajnal/features/sponsor/application/sponsor_controller.dart';
import 'package:hajnal/features/sponsor/application/sponsor_store.dart';
import 'package:hajnal/features/sponsor/presentation/sponsor_details.dart';

import 'sponsor_backups_test.dart' show BackupStore, FakeActions;

class ProfileStore extends BackupStore {
  SponsorProfile current = const SponsorProfile(name: 'Régi név', phone: '111');
  int writes = 0;

  @override
  Stream<SponsorProfile?> watchContact() => Stream.value(current);

  @override
  Future<void> updateContact({
    String? name,
    String? phone,
    DateTime? sinceLocalDate,
    bool clearSince = false,
    bool? anytime,
  }) async {
    writes++;
    current = SponsorProfile(
      name: name ?? current.name,
      phone: phone ?? current.phone,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('hu.elizerpist.hajnal/contact_picker');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  testWidgets(
    'a late native choice after session close preserves the saved contact',
    (tester) async {
      final pending = Completer<Object?>();
      messenger.setMockMethodCallHandler(channel, (_) => pending.future);
      final store = ProfileStore();
      final controller = SponsorController(store, FakeActions());
      final picker = PlatformContactPicker();
      await tester.pumpWidget(
        MaterialApp(
          home: SponsorDetailsPage(controller: controller, picker: picker),
        ),
      );
      await tester.pump();
      await tester.tap(find.byTooltip('Névjegyből frissítés'));
      await tester.pump();

      picker.dispose();
      await tester.runAsync(controller.close);
      pending.complete({'name': 'Késői név', 'phone': '222'});
      await tester.pump();
      await tester.pump();
      expect(store.writes, 0);
      expect(store.current.name, 'Régi név');
      expect(store.current.phone, '111');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      await tester.runAsync(store.changes.close);
    },
  );
}
