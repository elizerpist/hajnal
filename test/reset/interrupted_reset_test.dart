import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/core/reset/application/reset_coordinator.dart';
import 'package:hajnal/core/reset/application/reset_marker.dart';
import 'package:hajnal/core/reset/data/reset_data.dart';
import 'package:hajnal/core/voice/data/voice_repository.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/practice/data/practice_repository.dart';
import 'package:hajnal/features/recovery/data/recovery_repository.dart';
import 'package:hajnal/features/reflection/data/reflection_repository.dart';

class _DiskMarker implements ResetMarker {
  _DiskMarker(this.file);
  final File file;

  @override
  Future<bool> exists() => file.exists();
  @override
  Future<void> create() =>
      file.writeAsString('pending', flush: true).then((_) {});
  @override
  Future<void> clear() async {
    if (await file.exists()) await file.delete();
  }
}

void main() {
  test(
    'interrupted partial erase resumes before opening the database',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'hajnal-interrupted-reset-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final databaseFile = File('${directory.path}/hajnal.sqlite');
      final marker = _DiskMarker(File('${directory.path}/pending-reset'));
      final old = HajnalDatabase(NativeDatabase(databaseFile));
      final now = DateTime(2026, 12, 2, 12);
      final period = await RecoveryRepository(
        old,
      ).initialize(DateTime(2025), now);
      final practices = PracticeRepository(old);
      await practices.add(
        const PracticeContent(text: 'régi kártya'),
        activate: true,
      );
      final reflections = ReflectionRepository(old, practices);
      final reflection = await reflections.open(period.id, now);
      await reflections.saveDraft(reflection.copyWith(text: 'régi reflexió'));
      final voices = VoiceRepository(old, reflections.afterVoiceDeletion);
      const memoId = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
      await voices.createPendingFor(
        memoId,
        VoiceOwner.reflection(reflection.id),
        now,
      );
      await voices.confirmStarted(memoId);
      final audioDirectory = await Directory(
        '${directory.path}/voice',
      ).create();
      final audio = await File(
        '${audioDirectory.path}/$memoId.m4a',
      ).writeAsString('régi hang');
      final staging = await Directory(
        '${directory.path}/voice_staging',
      ).create();
      final pendingAudio = await File(
        '${staging.path}/pending.m4a',
      ).writeAsString('félkész');
      var closed = false;
      final first = ResetCoordinator<HajnalDatabase>(
        marker: marker,
        quiesce: () async {
          await old.close();
          closed = true;
        },
        erase: () async {
          expect(closed, isTrue);
          expect(await marker.exists(), isTrue);
          await audioDirectory.delete(recursive: true);
          throw StateError('interrupted after partial erase');
        },
        reopen: () async =>
            throw StateError('must not open before erase finishes'),
        closeOpened: (database) => database.close(),
      );
      await expectLater(first.start(), throwsStateError);
      expect(await marker.exists(), isTrue);
      expect(await databaseFile.exists(), isTrue);
      expect(await audio.exists(), isFalse);
      expect(await pendingAudio.exists(), isTrue);

      final events = <String>[];
      final resumed = ResetCoordinator<HajnalDatabase>(
        marker: _DiskMarker(marker.file),
        quiesce: () async {
          events.add('quiesce');
        },
        erase: () async {
          events.add('erase');
          expect(await marker.exists(), isTrue);
          await ResetData(
            directory,
            clearPins: () async {
              events.add('pins');
            },
          ).erase();
        },
        reopen: () async {
          events.add('open');
          expect(await marker.exists(), isTrue);
          expect(await databaseFile.exists(), isFalse);
          final fresh = HajnalDatabase(NativeDatabase(databaseFile));
          await fresh.customSelect('SELECT 1').get();
          return fresh;
        },
        closeOpened: (database) => database.close(),
      );
      final fresh = await resumed.resumeOrOpen();
      expect(events, ['quiesce', 'erase', 'pins', 'open']);
      expect(await marker.exists(), isFalse);
      expect(await pendingAudio.exists(), isFalse);
      expect(await fresh.select(fresh.recoveryPeriods).get(), isEmpty);
      expect(await fresh.select(fresh.dailyReflections).get(), isEmpty);
      expect(await fresh.select(fresh.practiceCards).get(), isEmpty);
      expect(await fresh.select(fresh.voiceMemos).get(), isEmpty);
      await fresh.close();
    },
  );
}
