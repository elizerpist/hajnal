import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/sponsor/application/contact_actions.dart';
import 'package:hajnal/features/sponsor/application/sponsor_controller.dart';
import 'package:hajnal/features/sponsor/application/sponsor_store.dart';
import 'package:hajnal/features/sponsor/presentation/sponsor_appointments.dart';
import 'package:intl/date_symbol_data_local.dart';

class FakeContacts implements ContactActions {
  @override
  Future<ContactActionResult> call(String phone) async =>
      ContactActionResult.opened;
  @override
  Future<ContactActionResult> sms(String phone) async =>
      ContactActionResult.opened;
}

class FakeSponsor implements SponsorStore {
  FakeSponsor(this.items, {this.profile});
  final List<SponsorAppointment> items;
  final SponsorProfile? profile;
  late final StreamController<List<SponsorAppointment>> updates =
      StreamController<List<SponsorAppointment>>.broadcast(
        sync: true,
        onListen: () => scheduleMicrotask(() => updates.add(List.of(items))),
      );
  @override
  Stream<SponsorProfile?> watchContact() => Stream.value(profile);
  @override
  Stream<List<SponsorTimeWindow>> watchAvailability() => Stream.value([]);
  @override
  Stream<List<SponsorBackup>> watchBackups() => Stream.value([]);
  @override
  Stream<List<SponsorTopic>> watchTopics() => Stream.value([]);
  @override
  Stream<List<SponsorAppointment>> watchAppointments() => updates.stream;
  @override
  Future<int> saveAppointment(DateTime day, int minute) async {
    items.add(
      SponsorAppointment(id: items.length + 1, localDate: day, minute: minute),
    );
    updates.add(List.of(items));
    return items.length;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() => initializeDateFormatting('hu'));
  testWidgets(
    'calendar saves an appointment and list shows saved earlier entries',
    (tester) async {
      final yesterday = DateUtils.dateOnly(
        DateTime.now(),
      ).subtract(const Duration(days: 1));
      final store = FakeSponsor([
        SponsorAppointment(
          id: 2,
          localDate: yesterday.subtract(const Duration(days: 1)),
          minute: 660,
        ),
        SponsorAppointment(id: 1, localDate: yesterday, minute: 600),
      ]);
      final controller = SponsorController(store, FakeContacts());
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('hu'),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          supportedLocales: const [Locale('hu')],
          theme: hajnalTheme(),
          home: SponsorAppointmentsPage(controller: controller),
        ),
      );
      await tester.pumpAndSettle();
      final add = find.text('Új találkozó erre a napra');
      await tester.ensureVisible(add);
      await tester.tap(add);
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(store.items, hasLength(3));
      await tester.ensureVisible(find.byTooltip('Lista mód'));
      await tester.tap(find.byTooltip('Lista mód'));
      await tester.pumpAndSettle();
      expect(find.text('Korábbi alkalmak'), findsOneWidget);
      expect(find.text('10:00 · Előre egyeztetett időpont'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('10:00 · Előre egyeztetett időpont')).dy,
        lessThan(
          tester.getTopLeft(find.text('11:00 · Előre egyeztetett időpont')).dy,
        ),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        await controller.close();
        await store.updates.close();
      });
      controller.dispose();
    },
  );
  testWidgets('a day without availability cannot be booked', (tester) async {
    final store = FakeSponsor(
      [],
      profile: const SponsorProfile(name: 'A', phone: '', anytime: false),
    );
    final controller = SponsorController(store, FakeContacts());
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('hu'),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('hu')],
        theme: hajnalTheme(),
        home: SponsorAppointmentsPage(controller: controller),
      ),
    );
    await tester.pumpAndSettle();
    final add = find.text('Új találkozó erre a napra');
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(find.text('A szponzor ezen a napon nem elérhető.'), findsOneWidget);
    expect(store.items, isEmpty);
    expect(find.byType(TimePickerDialog), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() async {
      await controller.close();
      await store.updates.close();
    });
    controller.dispose();
  });
  testWidgets('a late time picker result cannot write after session closes', (
    tester,
  ) async {
    final store = FakeSponsor([]);
    final controller = SponsorController(store, FakeContacts());
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('hu'),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('hu')],
        theme: hajnalTheme(),
        home: SponsorAppointmentsPage(controller: controller),
      ),
    );
    await tester.pumpAndSettle();
    final add = find.text('Új találkozó erre a napra');
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.runAsync(controller.close);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(store.items, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(store.updates.close);
    controller.dispose();
  });
}
