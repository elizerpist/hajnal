import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart'
    show FlutterQuillLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide VoiceMemo;
import 'package:hajnal/core/voice/data/voice_repository.dart';
import 'package:hajnal/features/meetings/application/meeting_store.dart';
import 'package:hajnal/features/meetings/data/meeting_repository.dart';
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/core/voice/application/voice_diagnostics.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/core/voice/data/voice_platform.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/application/reflection_store.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/reflection/presentation/reflection_page.dart';

import '../test/reflection/reflection_widget_test.dart' show MemoryReflection;
import '../test/voice/voice_coordinator_test.dart' show FakeStore;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Android voice fixture and real microphone lifecycle', (
    tester,
  ) async {
    final directory = await getApplicationSupportDirectory();
    final store = FakeStore();
    for (final (index, seconds) in [24, 68].indexed) {
      final id = '${index + 1}' * 32;
      store.ready[id] = VoiceMemo(
        id: id,
        owner: VoiceOwner.reflection(1),
        createdAt: DateTime.utc(2026, 1, index + 1),
        duration: Duration(seconds: seconds),
        byteLength: 100,
      );
    }
    final diagnostics = VoiceDiagnostics(enabled: true);
    final voicePlatform = MobileVoicePlatform(
      Directory('${directory.path}/voice-test'),
      diagnostics: diagnostics,
    );
    await voicePlatform.initializeDiagnostics();
    expect(diagnostics.buildInfo, contains('platform=Android'));
    expect(diagnostics.buildInfo, contains('os=API'));
    final audio = VoiceCoordinator(
      store,
      voicePlatform,
      diagnostics: diagnostics,
      newId: () => 'a' * 32,
    );
    final reflections = MemoryReflection();
    reflections.entry = ReflectionEntry(
      id: 1,
      periodId: 1,
      date: DateTime(2026),
      prompt: 'keep',
      text: 'Az én napom',
      snapshot: const PracticeSnapshot(text: 'Megállok egy pillanatra.'),
    );
    final controller = ReflectionController(reflections, voice: audio);
    await controller.open(1, reflections.entry.date);
    controller.move(1);
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        debugShowCheckedModeBanner: false,
        locale: const Locale('hu'),
        supportedLocales: const [Locale('hu')],
        localizationsDelegates: const [
          FlutterQuillLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: ReflectionPage(controller: controller),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => precacheImage(
        const AssetImage(
          'assets/artwork/reflection/daily_reflection_writing.png',
        ),
        tester.element(find.byType(Scaffold)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Új felvétel'));
    await tester.pumpAndSettle();

    Future<void> capture(String name) async {
      await tester.runAsync(() async {
        final ready = File('${directory.path}/voice-$name-ready');
        final copied = File('${directory.path}/voice-$name-copied');
        await ready.writeAsString('fixture', flush: true);
        final until = DateTime.now().add(const Duration(seconds: 45));
        while (!await copied.exists() && DateTime.now().isBefore(until)) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
        if (!await copied.exists()) {
          throw StateError('Voice screenshot not collected');
        }
      });
    }

    try {
      expect(find.text('Hangmemó 1'), findsOneWidget);
      expect(find.text('Hangmemó 2'), findsOneWidget);
      await capture('list');
      await tester.tap(find.text('Új felvétel'));
      await tester.pump();
      await tester.runAsync(() async {
        final deadline = DateTime.now().add(const Duration(seconds: 10));
        while (!audio.recording &&
            audio.error == null &&
            DateTime.now().isBefore(deadline)) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      });
      await tester.pump();
      expect(audio.error, isNull);
      expect(audio.recording, isTrue);
      await tester.ensureVisible(find.text('Leállítás'));
      await tester.pump();
      await capture('recording');
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(seconds: 2));
      });
      expect(audio.recording, isTrue);
      await tester.tap(find.text('Leállítás'));
      await tester.pump();
      await tester.runAsync(() async {
        final deadline = DateTime.now().add(const Duration(seconds: 10));
        while (audio.busy && DateTime.now().isBefore(deadline)) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      });
      await tester.pump();
      expect(audio.error, isNull);
      expect(store.ready['a' * 32]?.duration, greaterThan(Duration.zero));
      expect(store.ready['a' * 32]?.byteLength, greaterThan(0));
      await tester.runAsync(() => audio.play('a' * 32));
      expect(audio.error, isNull);
      expect(audio.isPlaying, isTrue);
      await tester.runAsync(() => audio.interrupt());
      expect(audio.isPlaying, isFalse);
      await tester.ensureVisible(find.byTooltip('Diagnosztika'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Diagnosztika'));
      await tester.pumpAndSettle();
      expect(find.text('Hangdiagnosztika'), findsOneWidget);
      await capture('diagnostics');
      await tester.tap(find.text('Napló másolása'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(seconds: 1)),
      );
      await tester.pump();
      expect(find.text('Napló másolva'), findsOneWidget);
      final clipboard = await tester.runAsync(
        () => Clipboard.getData(Clipboard.kTextPlain),
      );
      expect(clipboard?.text, contains('HAJNAL_VOICE_CAPTURE_V1'));
      expect(clipboard?.text, contains('engine.stop.result'));
      expect(clipboard?.text, contains('duration_ms='));
      expect(clipboard?.text, isNot(contains('Az én napom')));
      // Exercise the same native recorder with a persistent meeting owner while
      // the CI harness still has both network transports disabled.
      await tester.runAsync(() async {
        final temp = await directory.createTemp('meeting-voice-');
        final dbFile = File('${temp.path}/meeting.sqlite');
        final memoId = 'b' * 32;
        var database = HajnalDatabase(NativeDatabase(dbFile));
        final meetings = MeetingRepository(database);
        final series = await meetings.saveMeeting(
          MeetingDraft(
            name: 'Hangteszt',
            startDay: DateTime(2026, 1, 1),
            startMinute: 600,
            endMinute: 660,
          ),
        );
        final occurrence = await meetings.ensureOccurrence(
          series,
          DateTime(2026, 1, 1),
        );
        final owner = VoiceOwner.meeting(
          await meetings.ensureMemory(occurrence),
        );
        var platform = MobileVoicePlatform(temp);
        var voice = VoiceCoordinator(
          VoiceRepository(database, (_) async => false),
          platform,
          newId: () => memoId,
        );
        try {
          await voice.startFor(owner);
          expect(voice.recording, isTrue);
          await Future<void>.delayed(const Duration(seconds: 2));
          await voice.stop();
          expect(voice.error, isNull);
          final first = (await voice.watchOwner(owner).first).single;
          expect(first.owner, owner);
          expect(first.duration, greaterThan(Duration.zero));
          expect(first.byteLength, greaterThan(0));
          final savedFile = File('${temp.path}/voice/$memoId.m4a');
          expect(await savedFile.exists(), isTrue);
          await voice.close();
          await database.close();
          database = HajnalDatabase(NativeDatabase(dbFile));
          platform = MobileVoicePlatform(temp);
          voice = VoiceCoordinator(
            VoiceRepository(database, (_) async => false),
            platform,
          );
          final reopened = (await voice.watchOwner(owner).first).single;
          expect(reopened.id, memoId);
          expect(reopened.owner, owner);
          await voice.play(memoId);
          expect(voice.error, isNull);
          expect(voice.isPlaying, isTrue);
          await voice.interrupt();
          await voice.removeFor(memoId, owner);
          expect(await savedFile.exists(), isFalse);
        } finally {
          await voice.close();
          await database.close();
          await temp.delete(recursive: true);
        }
      });
      await capture('complete');
    } finally {
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      await tester.runAsync(audio.close);
      await reflections.enabled.close();
    }
  });
}
