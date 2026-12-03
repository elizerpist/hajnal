import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/artwork/artwork_catalog.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/sponsor/application/contact_actions.dart';
import 'package:hajnal/features/sponsor/application/contact_picker.dart';
import 'package:hajnal/features/sponsor/application/sponsor_controller.dart';
import 'package:hajnal/features/sponsor/application/sponsor_store.dart';
import 'package:hajnal/features/sponsor/presentation/sponsor_page.dart';
import 'package:intl/date_symbol_data_local.dart';

class VisualStore implements SponsorStore {
  @override
  Stream<SponsorProfile?> watchContact() => Stream.value(
    SponsorProfile(
      name: 'Anna',
      phone: '+36 30 123 4567',
      sinceLocalDate: DateTime(2023, 5, 6),
      anytime: false,
    ),
  );
  @override
  Stream<List<SponsorTimeWindow>> watchAvailability() => Stream.value(const [
    SponsorTimeWindow(weekday: 1, startMinute: 540, endMinute: 1080),
    SponsorTimeWindow(weekday: 2, startMinute: 600, endMinute: 1020),
  ]);
  @override
  Stream<List<SponsorBackup>> watchBackups() => Stream.value([]);
  @override
  Stream<List<SponsorAppointment>> watchAppointments() => Stream.value([]);
  @override
  Stream<List<SponsorTopic>> watchTopics() {
    final now = DateTime.utc(2026, 12, 1);
    return Stream.value([
      SponsorTopic(
        id: 1,
        title: 'Hogyan kezeljem a nehéz napokat?',
        takeaway: '',
        takeawayDocument: null,
        createdAtUtc: now,
        updatedAtUtc: now,
        discussedAtUtc: null,
        discussedPeriodId: null,
      ),
      SponsorTopic(
        id: 2,
        title: 'Az őszinteség ereje',
        takeaway: 'Nem kell egyedül megoldanom.',
        takeawayDocument: null,
        createdAtUtc: now,
        updatedAtUtc: now,
        discussedAtUtc: now,
        discussedPeriodId: 1,
      ),
    ]);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class VisualPicker implements ContactPicker {
  @override
  Future<SelectedContact?> pick() async => null;
  @override
  void dispose() {}
}

class VisualActions implements ContactActions {
  @override
  Future<ContactActionResult> call(String phone) async =>
      ContactActionResult.opened;
  @override
  Future<ContactActionResult> sms(String phone) async =>
      ContactActionResult.opened;
}

void main() {
  setUpAll(() => initializeDateFormatting('hu'));
  testWidgets('capture sponsor reference states when requested', (
    tester,
  ) async {
    final destination = Platform.environment['HAJNAL_SPONSOR_CAPTURE_DIR'];
    if (destination == null) return;
    await tester.runAsync(() async {
      final text = FontLoader('Roboto')
        ..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf'));
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await text.load();
      await icons.load();
    });
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = SponsorController(VisualStore(), VisualActions());
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: hajnalTheme(),
          locale: const Locale('hu'),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          supportedLocales: const [Locale('hu')],
          home: SponsorPage(controller: controller, picker: VisualPicker()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      final context = tester.element(find.byType(SponsorPage));
      for (final asset in [sponsorArtwork, sponsorAvatar, sponsorWorkArtwork]) {
        await precacheImage(AssetImage(asset), context);
      }
    });
    await tester.pumpAndSettle();
    Future<void> shot(String name) async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1);
        final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
        await Directory(destination).create(recursive: true);
        await File(
          '$destination/$name.png',
        ).writeAsBytes(bytes.buffer.asUint8List());
        image.dispose();
      });
    }

    await shot('sponsor-main');
    await tester.tap(find.text('Anna'));
    await tester.pumpAndSettle();
    await shot('sponsor-details');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Közös munkánk'));
    await tester.tap(find.text('Közös munkánk'));
    await tester.pumpAndSettle();
    await shot('sponsor-work-pending');
    await tester.tap(find.text('Útravalóim (1)'));
    await tester.pumpAndSettle();
    await shot('sponsor-work-takeaways');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => controller.close());
    controller.dispose();
  });
}
