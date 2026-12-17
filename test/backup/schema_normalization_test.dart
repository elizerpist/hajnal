import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'snapshot_repository_test.dart' show seed, repository;

void main() {
  test(
    'staged validation restores canonical write constraints and preserves ID high-water',
    () async {
      final sandbox = await Directory.systemTemp.createTemp('hajnal-schema-');
      try {
        final active = await Directory(
          '${sandbox.path}/android/private',
        ).create(recursive: true);
        await seed(active);
        final before = await File('${active.path}/hajnal.sqlite').readAsBytes();
        final repo = repository(active);
        final snapshot = await repo.snapshot(
          '${sandbox.path}/stage',
          portable: true,
        );
        final stagedPath = '${snapshot.directory}/hajnal.sqlite';
        var db = sqlite3.open(stagedPath);
        try {
          db.execute('DROP INDEX one_active_period');
          db.execute('DROP TRIGGER voice_memo_cleanup');
          db.execute(
            "UPDATE sqlite_sequence SET seq=500 WHERE name='recovery_periods'",
          );
        } finally {
          db.dispose();
        }
        await repo.validate(snapshot.directory, portable: true);
        db = sqlite3.open(stagedPath);
        try {
          expect(
            () => db.execute(
              "INSERT INTO recovery_periods(start_local_date,created_at_utc) VALUES('2027-01-01',1)",
            ),
            throwsA(isA<SqliteException>()),
            reason:
                'Imported rows must retain the app single-active-period invariant',
          );
          db.execute(
            "INSERT INTO recovery_periods(start_local_date,created_at_utc,closed_at_utc) VALUES('2024-01-01',1,2)",
          );
          expect(db.lastInsertRowId, 501);
          db.execute('DELETE FROM voice_memos WHERE memo_id=?', ['a' * 32]);
          expect(
            db.select('SELECT memo_id FROM voice_cleanup').single['memo_id'],
            'a' * 32,
          );
          expect(db.select('PRAGMA user_version').single.values.single, 25);
        } finally {
          db.dispose();
        }
        expect(
          await File('${active.path}/hajnal.sqlite').readAsBytes(),
          before,
        );
      } finally {
        await sandbox.delete(recursive: true);
      }
    },
    timeout: const Timeout(Duration(minutes: 1)),
  );
}
