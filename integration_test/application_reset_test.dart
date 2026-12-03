import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:hajnal/main.dart' as app;
import 'package:hajnal/features/onboarding/presentation/onboarding.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:hajnal/app/app_services.dart';
import 'package:hajnal/core/artwork/artwork_catalog.dart';
import 'package:hajnal/core/reset/data/platform_reset_marker.dart';
import 'package:hajnal/features/app_lock/data/secure_lock_store.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/practice/data/practice_repository.dart';
import 'package:hajnal/features/recovery/data/recovery_repository.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'native reset erases existing app state, resumes and records again',
    (tester) async {
      await tester.runAsync(() async {
        final marker = PlatformResetMarker();
        expect(await marker.exists(), isFalse);
        final support = await getApplicationSupportDirectory();
        final old = await AppServices.open();
        final period = await RecoveryRepository(
          old.database,
        ).initialize(DateTime(2025, 1, 1), DateTime.now());
        final entry = await old.reflection.open(period.id, DateTime.now());
        await old.reflection.saveDraft(entry.copyWith(text: 'régi reflexió'));
        await PracticeRepository(
          old.database,
        ).add(const PracticeContent(text: 'régi kártya'), activate: true);
        final voice = await Directory(
          '${support.path}/voice',
        ).create(recursive: true);
        final oldAudio = await File(
          '${voice.path}/aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.m4a',
        ).writeAsString('régi hang');
        const pins = SecureLockStore();
        const pinSlot = 'lock-aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
        const orphanSlot = 'lock-bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
        const unrelatedSlot = 'another-component-key';
        await pins.write(pinSlot, 'régi PIN');
        await pins.write(orphanSlot, 'árva PIN');
        await pins.write(unrelatedSlot, 'megőrzendő');
        final coordinator = AppServices.resetCoordinator(
          quiesce: () => old.close(),
        );
        var fresh = await coordinator.start();
        expect(await oldAudio.exists(), isFalse);
        expect(await pins.read(pinSlot), isNull);
        expect(await pins.read(orphanSlot), isNull);
        expect(await pins.read(unrelatedSlot), 'megőrzendő');
        await pins.delete(unrelatedSlot);
        expect(
          await fresh.database.select(fresh.database.recoveryPeriods).get(),
          isEmpty,
        );
        expect(
          await fresh.database.select(fresh.database.dailyReflections).get(),
          isEmpty,
        );
        expect(
          await fresh.database.select(fresh.database.practiceCards).get(),
          isEmpty,
        );
        expect(await marker.exists(), isFalse);
        expect(
          (await rootBundle.load(dashboardArtwork.asset)).lengthInBytes,
          greaterThan(0),
        );
        await fresh.close();
        // A pending marker must be completed before opening a fresh database.
        await marker.create();
        final recovery = AppServices.resetCoordinator(quiesce: () async {});
        fresh = await recovery.resumeOrOpen();
        expect(await marker.exists(), isFalse);
        final today = DateTime.now();
        final freshPeriod = await RecoveryRepository(
          fresh.database,
        ).initialize(today, today);
        final reflection = await fresh.reflection.open(freshPeriod.id, today);
        await fresh.voice.startFor(VoiceOwner.reflection(reflection.id));
        expect(fresh.voice.recording, isTrue, reason: fresh.voice.error);
        await Future<void>.delayed(const Duration(seconds: 2));
        await fresh.voice.stop();
        final memos = await fresh.voice
            .watchOwner(VoiceOwner.reflection(reflection.id))
            .first;
        expect(memos, hasLength(1));
        expect(memos.single.duration, greaterThan(Duration.zero));
        await fresh.close();
      });
    },
  );
  testWidgets('dashboard confirmation resets the running app to onboarding', (
    tester,
  ) async {
    await app.main();
    Future<void> waitFor(Finder finder) async {
      for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
      }
      expect(finder, findsOneWidget);
    }

    await waitFor(find.byTooltip('Menü'));
    await tester.tap(find.byTooltip('Menü'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alkalmazás alaphelyzetbe állítása'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mégse'));
    await tester.pumpAndSettle();
    expect(find.byType(Onboarding), findsNothing);
    await tester.tap(find.text('Alkalmazás alaphelyzetbe állítása'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Minden törlése'));
    await waitFor(find.byType(Onboarding));
    await waitFor(find.text('Kezdjük el'));
    await tester.tap(find.byTooltip('Bezárás'));
    await waitFor(find.byTooltip('Menü'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
  });
}
