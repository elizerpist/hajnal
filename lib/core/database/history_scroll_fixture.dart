import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;

import 'hajnal_database.dart';

const historyScrollFixtureEnabled = bool.fromEnvironment(
  'HAJNAL_HISTORY_SCROLL_FIXTURE',
);

/// Data for the signed scroll-test build. The marker contains no user data and
/// survives an in-app reset, so that a reset cannot bring the sample back.
class HistoryScrollFixture {
  static const periodId = -20250101;
  static const markerName = '.history-scroll-fixture-v1';
  static const _entriesPerType = 100;
  static const _year = 2025;
  static const _panic = [
    'Vettem néhány lassú levegőt.',
    'Ittam egy pohár vizet, és vártam egy percet.',
    'Találtam egy nyugodtabb helyet.',
    'Eszembe jutott, kit hívhatok fel.',
  ];
  static const _reflections = [
    'Ma jólesett egy rövid séta.',
    'Este megálltam egy percre, és átgondoltam a napomat.',
    'Ma megköszöntem valakinek a segítségét.',
    'Könnyebb volt, amikor kisebb lépésekre bontottam a napot.',
  ];

  static Future<void> install(HajnalDatabase db, Directory directory) async {
    final marker = File(p.join(directory.path, markerName));
    if (await marker.exists()) return;
    await db.transaction(() async {
      final existing = await (db.select(
        db.recoveryPeriods,
      )..where((period) => period.id.equals(periodId))).getSingleOrNull();
      if (existing != null) return;
      await db
          .into(db.recoveryPeriods)
          .insert(
            RecoveryPeriodsCompanion.insert(
              id: const Value(periodId),
              startLocalDate: '2025-01-01',
              createdAtUtc: DateTime(_year).toUtc(),
              closedAtUtc: Value(DateTime(_year + 1).toUtc()),
            ),
          );
      final panicDays = _days(308713);
      final reflectionDays = _days(820941);
      await db.batch((batch) {
        batch.insertAll(db.survivalNotes, [
          for (final (index, day) in panicDays.indexed)
            SurvivalNotesCompanion.insert(
              id: Value(periodId - index),
              createdAtUtc: day.toUtc(),
              periodId: const Value(periodId),
              body: 'Minta ${index + 1}. ${_panic[index % _panic.length]}',
            ),
        ]);
        batch.insertAll(db.dailyReflections, [
          for (final (index, day) in reflectionDays.indexed)
            DailyReflectionsCompanion.insert(
              id: Value(periodId - index),
              periodId: periodId,
              localDate: day.toIso8601String().substring(0, 10),
              completed: const Value(true),
              body: Value(
                'Minta ${index + 1}. ${_reflections[index % _reflections.length]}',
              ),
            ),
        ]);
      });
    });
    await marker.writeAsString('1', flush: true);
  }

  static Iterable<DateTime> _days(int seed) {
    final offsets = List.generate(365, (index) => index)..shuffle(Random(seed));
    return offsets
        .take(_entriesPerType)
        .map((day) => DateTime(_year, 1, day + 1, 12));
  }
}
