import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/artwork/artwork_catalog.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/core/reset/application/reset_coordinator.dart';
import 'package:hajnal/core/reset/application/reset_marker.dart';
import 'package:hajnal/core/reset/data/reset_data.dart';
import 'package:hajnal/core/voice/data/voice_repository.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/practice/data/practice_repository.dart';
import 'package:hajnal/features/recovery/data/recovery_repository.dart';
import 'package:hajnal/features/recovery/domain/calendar.dart';
import 'package:hajnal/features/reflection/data/reflection_repository.dart';

class FileMarker implements ResetMarker {
  FileMarker(this.file);
  final File file;
  @override
  Future<void> create() =>
      file.writeAsString('pending', flush: true).then((_) {});
  @override
  Future<bool> exists() => file.exists();
  @override
  Future<void> clear() async {
    if (await file.exists()) await file.delete();
  }
}

void main() {
  test(
    'populated installation resets, reopens empty and supports new reflections',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'hajnal-full-reset',
      );
      addTearDown(() => directory.delete(recursive: true));
      final path = '${directory.path}/hajnal.sqlite';
      var db = HajnalDatabase(NativeDatabase(File(path)));
      final now = DateTime(2026, 12, 2, 12);
      final period = await RecoveryRepository(
        db,
      ).initialize(DateTime(2025, 1, 1), now);
      final practices = PracticeRepository(db);
      await practices.add(
        const PracticeContent(text: 'régi kártya'),
        activate: true,
      );
      final reflections = ReflectionRepository(db, practices);
      final draft = await reflections.open(period.id, now);
      await reflections.saveDraft(draft.copyWith(text: 'régi reflexió'));
      final voices = VoiceRepository(db, reflections.afterVoiceDeletion);
      final memoId = '12345678901234567890123456789012';
      await voices.createPendingFor(
        memoId,
        VoiceOwner.reflection(draft.id),
        now,
      );
      await voices.confirmStarted(memoId);
      final voiceDir = await Directory('${directory.path}/voice').create();
      final voiceFile = await File(
        '${voiceDir.path}/$memoId.m4a',
      ).writeAsString('voice');
      final marker = FileMarker(File('${directory.path}/marker'));
      var stopped = false;
      final reset = ResetCoordinator<HajnalDatabase>(
        marker: marker,
        quiesce: () async {
          await db.close();
          stopped = true;
        },
        erase: () async {
          expect(stopped, isTrue);
          await ResetData(directory, clearPins: () async {}).erase();
        },
        reopen: () async {
          final fresh = HajnalDatabase(NativeDatabase(File(path)));
          await fresh.customSelect('SELECT 1').get();
          return fresh;
        },
        closeOpened: (value) => value.close(),
      );
      db = await reset.start();
      expect(await voiceFile.exists(), isFalse);
      expect(await marker.exists(), isFalse);
      expect(await db.select(db.recoveryPeriods).get(), isEmpty);
      expect(await db.select(db.dailyReflections).get(), isEmpty);
      expect(await db.select(db.practiceCards).get(), isEmpty);
      expect(await db.select(db.voiceMemos).get(), isEmpty);
      expect(await db.select(db.onboardingProfiles).get(), isEmpty);
      expect(await db.select(db.styleSettings).get(), isEmpty);
      expect((await db.select(db.lockSettings).getSingle()).mode, 0);
      expect(await File(dashboardArtwork.asset).exists(), isTrue);
      final freshPeriod = await RecoveryRepository(db).initialize(now, now);
      expect(cleanDays(DateTime.parse(freshPeriod.startLocalDate), now), 0);
      final freshReflections = ReflectionRepository(db, PracticeRepository(db));
      final freshDraft = await freshReflections.open(freshPeriod.id, now);
      final freshVoices = VoiceRepository(
        db,
        freshReflections.afterVoiceDeletion,
      );
      await freshVoices.createPendingFor(
        memoId,
        VoiceOwner.reflection(freshDraft.id),
        now,
      );
      expect(await freshVoices.confirmStarted(memoId), isTrue);
      await db.close();
      db = HajnalDatabase(NativeDatabase(File(path)));
      expect((await db.select(db.recoveryPeriods).get()), hasLength(1));
      expect((await db.select(db.voiceMemos).get()), hasLength(1));
      await db.close();
    },
  );
}
