import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/onboarding/application/date_picker.dart';
import 'package:hajnal/features/sponsor/application/contact_actions.dart';
import 'package:hajnal/features/sponsor/application/contact_picker.dart';
import 'package:hajnal/features/sponsor/application/sponsor_controller.dart';
import 'package:hajnal/features/sponsor/application/sponsor_store.dart';
import 'package:hajnal/features/sponsor/application/time_picker.dart';
import 'package:hajnal/features/sponsor/presentation/sponsor_details.dart';
import 'package:intl/date_symbol_data_local.dart';

class DetailsStore implements SponsorStore {
  final windows = <SponsorTimeWindow>[
    const SponsorTimeWindow(weekday: 1, startMinute: 540, endMinute: 1080),
    const SponsorTimeWindow(
      weekday: 2,
      startMinute: 600,
      endMinute: 1020,
      enabled: false,
    ),
  ];
  late final StreamController<List<SponsorTimeWindow>> changes =
      StreamController<List<SponsorTimeWindow>>.broadcast(
        sync: true,
        onListen: () => scheduleMicrotask(() => changes.add(List.of(windows))),
      );
  final writes = <SponsorTimeWindow>[];
  final dates = <DateTime>[];
  @override
  Stream<SponsorProfile?> watchContact() => Stream.value(
    const SponsorProfile(name: 'Anna', phone: '123', anytime: false),
  );
  @override
  Stream<List<SponsorTimeWindow>> watchAvailability() => changes.stream;

  @override
  Stream<List<SponsorBackup>> watchBackups() => Stream.value([]);
  @override
  Stream<List<SponsorAppointment>> watchAppointments() => Stream.value([]);
  @override
  Stream<List<SponsorTopic>> watchTopics() => Stream.value([]);
  @override
  Future<void> updateContact({
    String? name,
    String? phone,
    DateTime? sinceLocalDate,
    bool clearSince = false,
    bool? anytime,
  }) async {
    if (sinceLocalDate != null) dates.add(sinceLocalDate);
  }

  @override
  Future<void> setAvailability(SponsorTimeWindow window) async {
    writes.add(window);
    final index = windows.indexWhere((w) => w.weekday == window.weekday);
    if (index < 0) {
      windows.add(window);
    } else {
      windows[index] = window;
    }
    changes.add(List.of(windows));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class DetailsActions implements ContactActions {
  @override
  Future<ContactActionResult> call(String phone) async =>
      ContactActionResult.opened;
  @override
  Future<ContactActionResult> sms(String phone) async =>
      ContactActionResult.opened;
}

class DetailsPicker implements ContactPicker {
  @override
  Future<SelectedContact?> pick() async => null;
  @override
  void dispose() {}
}

class FakeDatePicker implements DatePicker {
  DatePickerResult result = DatePicked(DateTime(2024, 5, 6));
  final requests = <DateTime>[];
  @override
  Future<DatePickerResult> pick(DateTime initial, DateTime today) async {
    requests.add(initial);
    return result;
  }
}

class FakeTimePicker implements TimePicker {
  TimePickerResult result = const TimePicked(660);
  final requests = <int>[];
  @override
  Future<TimePickerResult> pick(int minuteOfDay) async {
    requests.add(minuteOfDay);
    return result;
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('hu'));
  testWidgets('weekday selection changes the editor and saves only that day', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = DetailsStore();
    final controller = SponsorController(store, DetailsActions());
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('hu'),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('hu')],
        home: SponsorDetailsPage(
          controller: controller,
          picker: DetailsPicker(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hétfő'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('sponsor-day-2')));
    await tester.tap(find.byKey(const Key('sponsor-day-2')));
    await tester.pumpAndSettle();
    expect(find.text('Kedd'), findsOneWidget);
    expect(find.text('Hétfő'), findsNothing);
    expect(find.text('10:00'), findsOneWidget);
    await tester.tap(find.byKey(const Key('sponsor-day-enabled')));
    await tester.pumpAndSettle();
    expect(store.writes, hasLength(1));
    expect(store.writes.single.weekday, 2);
    expect(store.writes.single.enabled, isTrue);
    expect(store.writes.single.startMinute, 600);
    await tester.ensureVisible(find.byKey(const Key('sponsor-time-start')));
    await tester.tap(find.byKey(const Key('sponsor-time-start')));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.keyboard_outlined));
    await tester.pumpAndSettle();
    final hourInput = find
        .descendant(
          of: find.byType(TimePickerDialog),
          matching: find.byType(TextField),
        )
        .first;
    await tester.enterText(hourInput, '11');
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(store.writes, hasLength(2));
    expect(store.writes.last.weekday, 2);
    expect(store.writes.last.startMinute, 660);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => controller.close());
    controller.dispose();
    await tester.runAsync(() => store.changes.close());
  });
  testWidgets(
    'native picker ports save the selected date and time; cancellation preserves them',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = DetailsStore();
      final controller = SponsorController(store, DetailsActions());
      final datePicker = FakeDatePicker();
      final timePicker = FakeTimePicker();
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('hu'),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          supportedLocales: const [Locale('hu')],
          home: SponsorDetailsPage(
            controller: controller,
            picker: DetailsPicker(),
            datePicker: datePicker,
            timePicker: timePicker,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Szponzorom mióta'));
      await tester.pumpAndSettle();
      expect(datePicker.requests, hasLength(1));
      expect(store.dates, [DateTime(2024, 5, 6)]);
      datePicker.result = const DatePickCancelled();
      await tester.tap(find.text('Szponzorom mióta'));
      await tester.pumpAndSettle();
      expect(store.dates, [DateTime(2024, 5, 6)]);

      await tester.ensureVisible(find.byKey(const Key('sponsor-day-2')));
      await tester.tap(find.byKey(const Key('sponsor-day-2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sponsor-day-enabled')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('sponsor-time-start')));
      await tester.tap(find.byKey(const Key('sponsor-time-start')));
      await tester.pumpAndSettle();
      expect(timePicker.requests, [600]);
      expect(store.writes.last.weekday, 2);
      expect(store.writes.last.startMinute, 660);
      final writes = store.writes.length;
      timePicker.result = const TimePickCancelled();
      await tester.tap(find.byKey(const Key('sponsor-time-start')));
      await tester.pumpAndSettle();
      expect(store.writes, hasLength(writes));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() => controller.close());
      controller.dispose();
      await tester.runAsync(() => store.changes.close());
    },
  );
}
