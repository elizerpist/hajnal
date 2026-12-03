import 'dart:async';

import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/history/application/history_deletion_coordinator.dart';
import 'package:hajnal/features/history/application/history_store.dart';
import 'package:hajnal/features/history/data/history_deletion_repository.dart';
import 'package:hajnal/features/history/data/history_repository.dart';
import 'package:hajnal/features/sponsor/data/sponsor_repository.dart';

void main() {
  test(
    'discussion reacts once, and both deletion paths preserve other topics',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      var now = DateTime.utc(2024, 1, 3);
      final sponsor = SponsorRepository(db, now: () => now);
      final period1 = await db
          .into(db.recoveryPeriods)
          .insert(
            RecoveryPeriodsCompanion.insert(
              startLocalDate: '2024-01-01',
              createdAtUtc: DateTime.utc(2024),
            ),
          );
      final oldId = await sponsor.saveTopic('Első időszak');
      final pendingId = await sponsor.saveTopic('Még függő');
      final stream = StreamIterator(HistoryRepository(db).watch());
      addTearDown(stream.cancel);
      expect(await stream.moveNext(), isTrue);
      expect(stream.current.single.sponsorTopics, isEmpty);
      await sponsor.discussTopic(oldId, 'Gondolat', null);
      expect(
        await stream.moveNext().timeout(const Duration(seconds: 5)),
        isTrue,
      );
      expect(stream.current.single.sponsorTopics.single.id, oldId);
      await sponsor.discussTopic(oldId, 'Második kísérlet', null);
      expect(
        (await HistoryRepository(
          db,
        ).watch().first).single.sponsorTopics.single.takeaway,
        'Gondolat',
      );
      await (db.update(
        db.recoveryPeriods,
      )..where((p) => p.id.equals(period1))).write(
        RecoveryPeriodsCompanion(
          closedAtUtc: drift.Value(DateTime.utc(2024, 2)),
        ),
      );
      await db
          .into(db.recoveryPeriods)
          .insert(
            RecoveryPeriodsCompanion.insert(
              startLocalDate: '2024-02-01',
              createdAtUtc: DateTime.utc(2024, 2),
            ),
          );
      now = DateTime.utc(2024, 2, 3);
      final newId = await sponsor.saveTopic('Másik időszak');
      await sponsor.discussTopic(newId, 'Másik gondolat', null);
      final deletion = HistoryDeletionCoordinator(
        HistoryDeletionRepository(
          db,
          resolveDueMemoriesForPeriod: (_) async {},
          deleteDiscussedForPeriod: sponsor.deleteDiscussedForPeriod,
        ),
        stopAudio: () async {},
        cleanupAudio: () async {},
        revokeAttendance: (_) async {},
        deleteSponsorTopic: sponsor.deleteTopic,
      );
      // A later failure must roll back the owner deletion in the same transaction.
      await db.customStatement(
        "CREATE TRIGGER fail_sponsor_period_delete BEFORE DELETE ON recovery_periods WHEN OLD.id = $period1 BEGIN SELECT RAISE(ABORT, 'test'); END",
      );
      await expectLater(deletion.deletePeriod(period1), throwsA(anything));
      expect(
        (await sponsor.watchTopics().first).map((t) => t.id),
        contains(oldId),
      );
      await db.customStatement('DROP TRIGGER fail_sponsor_period_delete');
      await deletion.deletePeriod(period1);
      var remaining = await sponsor.watchTopics().first;
      expect(remaining.map((t) => t.id).toSet(), {pendingId, newId});
      expect(
        (await HistoryRepository(
          db,
        ).watch().first).single.sponsorTopics.single.id,
        newId,
      );
      await deletion.deleteEvent(
        HistoryEvent(HistoryEventType.sponsor, now, '', sponsorTopicId: newId),
      );
      remaining = await sponsor.watchTopics().first;
      expect(remaining.map((t) => t.id), [pendingId]);
      expect(
        (await HistoryRepository(db).watch().first).single.sponsorTopics,
        isEmpty,
      );
    },
  );
}
