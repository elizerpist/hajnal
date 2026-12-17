import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/core/theme/domain/style_definitions.dart';
import 'package:hajnal/features/onboarding/application/onboarding_draft.dart'
    as onboarding;
import 'package:hajnal/features/backup/application/backup_ports.dart';
import 'package:hajnal/features/backup/data/backup_snapshot_repository.dart';
import 'package:hajnal/features/backup/data/backup_snapshot_files.dart';
import 'package:hajnal/features/backup/data/backup_workspace.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  late Directory sandbox, source, target;
  setUp(() async {
    sandbox = await Directory.systemTemp.createTemp('hajnal-snapshot-');
    source = await Directory(
      '${sandbox.path}/android/private',
    ).create(recursive: true);
    target = await Directory(
      '${sandbox.path}/ios/Documents',
    ).create(recursive: true);
    await Directory('${sandbox.path}/validation-work').create();
    await seed(source);
    await seed(target, old: true);
  });
  tearDown(() => sandbox.delete(recursive: true));

  test(
    'portable snapshot replaces twice, preserves all target lock modes and unrelated files',
    () async {
      final repo = repository(source);
      final snapshot = await repo.snapshot(
        '${sandbox.path}/portable',
        portable: true,
      );
      final destination = repository(target);
      await File('${target.path}/unrelated.txt').writeAsString('keep');
      await File(
        '${target.path}/.history-scroll-fixture-v1',
      ).writeAsString('1');
      for (final mode in [0, 1, 2, 3]) {
        final db = sqlite3.open('${target.path}/hajnal.sqlite');
        db.execute(
          'UPDATE lock_settings SET mode=?, credential_slot=?, failed_attempts=2, retry_deadline=4, retry_boot=?',
          [mode, mode == 0 ? null : 'lock-${'b' * 32}', 'target-boot'],
        );
        db.dispose();
        await destination.keepTargetLocalState(snapshot.directory);
        expect(
          await File(
            '${snapshot.directory}/.history-scroll-fixture-v1',
          ).exists(),
          isTrue,
          reason:
              'Target-local marker prevents re-seeding test content after full replacement',
        );
        await destination.replace(snapshot.directory);
        await destination.replace(snapshot.directory);
        await destination.validateCurrent();
        final installed = sqlite3.open('${target.path}/hajnal.sqlite');
        expect(
          installed
              .select('SELECT id FROM recovery_periods')
              .map((r) => r['id']),
          [1, 2],
        );
        expect(
          installed.select('SELECT body FROM survival_notes').single['body'],
          'draft',
        );
        expect(
          installed
              .select('SELECT mode, retry_boot FROM lock_settings')
              .single
              .values,
          [mode, 'target-boot'],
        );
        expect(
          installed.select('SELECT * FROM sponsor_contacts').single['name'],
          'hidden sponsor',
        );
        expect(
          installed.select('SELECT * FROM practice_cards').single['status'],
          'active',
        );
        expect(
          installed.select('SELECT * FROM meetings').single['name'],
          'hidden meeting',
        );
        expect(
          installed
              .select('SELECT * FROM reflection_practice_answers')
              .single['card_id'],
          20,
        );
        expect(
          installed
              .select('SELECT * FROM onboarding_profiles')
              .single['modules'],
          0,
        );
        expect(installed.select('SELECT * FROM style_settings').length, 1);
        installed.dispose();
        expect(
          await File('${target.path}/voice/${'a' * 32}.m4a').readAsBytes(),
          [1, 2, 3, 4],
        );
        expect(
          await File('${target.path}/voice/${'c' * 32}.m4a').exists(),
          isFalse,
        );
        expect(
          await File('${target.path}/unrelated.txt').readAsString(),
          'keep',
        );
        expect(
          await Directory('${sandbox.path}/validation-work').list().toList(),
          isEmpty,
        );
      }
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    'portable removes fixture, all secrets, unfinished media and free-page secrets; rollback retains them',
    () async {
      final raw = sqlite3.open('${source.path}/hajnal.sqlite');
      raw.execute(
        "UPDATE lock_settings SET mode=1,credential_slot='lock-${'d' * 32}',failed_attempts=7,retry_boot='private-secret'",
      );
      raw.execute(
        "INSERT INTO recovery_periods(id,start_local_date,created_at_utc,closed_at_utc) VALUES(-20250101,'2025-01-01',1,2)",
      );
      raw.execute(
        "INSERT INTO survival_notes(id,body,created_at_utc,period_id) VALUES(-7,'fixture',1,-20250101)",
      );
      raw.execute(
        "INSERT INTO voice_memos(memo_id,survival_note_id,created_at_utc,state) VALUES(?,11,1,'pending')",
        ['e' * 32],
      );
      raw.dispose();
      await Directory('${source.path}/voice_staging').create();
      await File(
        '${source.path}/voice_staging/${'e' * 32}.m4a',
      ).writeAsBytes([9]);
      await File(
        '${source.path}/.history-scroll-fixture-v1',
      ).writeAsString('1');
      final activeBefore = await File(
        '${source.path}/hajnal.sqlite',
      ).readAsBytes();
      final repo = repository(source);
      final portable = await repo.snapshot(
        '${sandbox.path}/portable',
        portable: true,
      );
      final rollback = await repo.snapshot(
        '${sandbox.path}/rollback',
        portable: false,
      );
      expect(
        await File('${source.path}/hajnal.sqlite').readAsBytes(),
        activeBefore,
      );
      final db = sqlite3.open('${portable.directory}/hajnal.sqlite');
      expect(
        db.select('SELECT * FROM lock_settings').single['credential_slot'],
        isNull,
      );
      expect(db.select('SELECT * FROM recovery_periods WHERE id<0'), isEmpty);
      expect(db.select('SELECT * FROM voice_memos').length, 3);
      db.dispose();
      expect(
        String.fromCharCodes(
          await File('${portable.directory}/hajnal.sqlite').readAsBytes(),
        ),
        isNot(contains('private-secret')),
      );
      expect(portable.files, isNot(contains('.history-scroll-fixture-v1')));
      expect(
        rollback.files,
        containsAll([
          '.history-scroll-fixture-v1',
          'voice_staging/${'e' * 32}.m4a',
        ]),
      );
      await repository(target).replace(rollback.directory);
      final restored = sqlite3.open('${target.path}/hajnal.sqlite');
      expect(
        restored.select('SELECT * FROM lock_settings').single['retry_boot'],
        'private-secret',
      );
      expect(restored.select('SELECT * FROM voice_memos').length, 4);
      restored.dispose();
    },
  );

  test(
    'only staged supported older schema is migrated by the app migrator',
    () async {
      final repo = repository(source);
      final snapshot = await repo.snapshot(
        '${sandbox.path}/staged',
        portable: true,
      );
      final db = sqlite3.open('${snapshot.directory}/hajnal.sqlite');
      db.execute('ALTER TABLE recovery_periods DROP COLUMN name');
      db.execute('ALTER TABLE survival_notes DROP COLUMN local_date');
      db.execute('ALTER TABLE survival_notes DROP COLUMN revision');
      db.execute('PRAGMA user_version=24');
      db.dispose();
      expect(
        (await repo.validate(snapshot.directory, portable: true)).schemaVersion,
        25,
      );
      final sourceDb = sqlite3.open('${source.path}/hajnal.sqlite');
      expect(sourceDb.select('PRAGMA user_version').single.values.single, 25);
      sourceDb.dispose();
    },
  );

  test('one strict path policy covers archive and snapshots', () {
    for (final path in [
      '../hajnal.sqlite',
      '/hajnal.sqlite',
      'voice/../hajnal.sqlite',
      'voice/${'a' * 32}.m4a\n',
      r'voice\memo.m4a',
      'artwork/artwork-1-1.img/extra',
    ]) {
      expect(isBackupFilePath(path, portable: false), isFalse, reason: path);
    }
    expect(isBackupFilePath('voice/${'a' * 32}.m4a', portable: true), isTrue);
    expect(
      isBackupFilePath('voice_staging/${'a' * 32}.m4a', portable: true),
      isFalse,
    );
    expect(
      isBackupFilePath('voice_staging/${'a' * 32}.m4a', portable: false),
      isTrue,
    );
  });

  for (final defect in [
    'missing ready',
    'wrong length',
    'FK',
    'settings',
    'style',
    'schema',
    'corrupt',
    'external',
    'symlink',
    'owner',
    'column',
    'table',
    'trigger',
    'boolean',
  ]) {
    test('rejects $defect before changing target', () async {
      final repo = repository(source);
      final snapshot = await repo.snapshot(
        '${sandbox.path}/staged',
        portable: true,
      );
      final file = File('${snapshot.directory}/hajnal.sqlite');
      if (defect == 'missing ready') {
        await File('${snapshot.directory}/voice/${'a' * 32}.m4a').delete();
      } else if (defect == 'wrong length') {
        await File(
          '${snapshot.directory}/voice/${'a' * 32}.m4a',
        ).writeAsBytes([1]);
      } else if (defect == 'external') {
        await File('${snapshot.directory}/unexpected').writeAsString('bad');
      } else if (defect == 'symlink') {
        await File('${snapshot.directory}/voice/${'a' * 32}.m4a').delete();
        await Link(
          '${snapshot.directory}/voice/${'a' * 32}.m4a',
        ).create('${source.path}/voice/${'a' * 32}.m4a');
      } else if (defect == 'corrupt') {
        await file.writeAsBytes([1, 2, 3]);
      } else {
        final db = sqlite3.open(file.path);
        if (defect == 'FK') {
          db.execute('UPDATE daily_reflections SET period_id=999');
        }
        if (defect == 'settings') {
          db.execute('UPDATE onboarding_profiles SET modules=512');
        }
        if (defect == 'style') {
          db.execute("UPDATE style_settings SET payload='{}'");
        }
        if (defect == 'owner') {
          db.execute('PRAGMA ignore_check_constraints=ON');
          db.execute(
            'UPDATE voice_memos SET reflection_id=NULL,meeting_memory_id=NULL,survival_note_id=NULL',
          );
        }
        if (defect == 'column') {
          db.execute('ALTER TABLE recovery_periods DROP COLUMN name');
        }
        if (defect == 'table') db.execute('DROP TABLE sponsor_contacts');
        if (defect == 'trigger') {
          db.execute(
            'CREATE TRIGGER unexpected AFTER INSERT ON recovery_periods BEGIN DELETE FROM lock_settings; END',
          );
        }
        if (defect == 'boolean') {
          db.execute('PRAGMA ignore_check_constraints=ON');
          db.execute('UPDATE onboarding_profiles SET completed=3');
        }
        if (defect == 'schema') db.execute('PRAGMA user_version=26');
        db.dispose();
      }
      final before = await file.readAsBytes();
      await expectLater(
        repo.validate(snapshot.directory, portable: true),
        throwsA(isA<BackupProblem>()),
      );
      expect(await file.readAsBytes(), before);
      expect(
        await Directory('${sandbox.path}/validation-work').list().toList(),
        isEmpty,
      );
      final db = sqlite3.open('${target.path}/hajnal.sqlite');
      expect(db.select('SELECT id FROM recovery_periods').single['id'], 99);
      db.dispose();
    });
  }
}

Future<void> seed(Directory root, {bool old = false}) async {
  final db = HajnalDatabase(NativeDatabase(File('${root.path}/hajnal.sqlite')));
  await db.customSelect('SELECT 1').get();
  await db.customStatement(
    "INSERT INTO recovery_periods(id,start_local_date,created_at_utc,closed_at_utc) VALUES(?, '2026-01-01',1,NULL)",
    [old ? 99 : 1],
  );
  if (!old) {
    await db.customStatement(
      "INSERT INTO recovery_periods(id,start_local_date,created_at_utc,closed_at_utc) VALUES(2,'2025-01-01',1,2)",
    );
    await db.customStatement(
      "INSERT INTO survival_notes(id,body,created_at_utc,period_id,published) VALUES(11,'draft',1,1,0)",
    );
    await db.customStatement(
      "INSERT INTO daily_reflections(id,period_id,local_date,completed) VALUES(12,2,'2025-04-04',1)",
    );
    await db.customStatement(
      "INSERT INTO voice_memos(memo_id,reflection_id,created_at_utc,duration_ms,byte_length,state) VALUES(?,12,1,1000,4,'ready')",
      ['a' * 32],
    );
    await db.customStatement(
      "INSERT INTO onboarding_profiles(id,modules,completed) VALUES(1,0,1)",
    );
    await db.customStatement(
      "INSERT INTO sponsor_contacts(id,name) VALUES(1,'hidden sponsor')",
    );
    await db.customStatement(
      "INSERT INTO practice_cards(id,card_text,status,created_at_utc,updated_at_utc) VALUES(20,'card','active',1,1)",
    );
    await db.customStatement(
      "INSERT INTO practice_entries(id,period_id,local_date,card_id,card_text,answer,completed) VALUES(21,1,'2026-01-02',20,'card','answer',1)",
    );
    await db.customStatement(
      "INSERT INTO reflection_practice_answers(reflection_id,card_id,card_text,observation) VALUES(12,20,'card','observation')",
    );
    await db.customStatement(
      "INSERT INTO meetings(id,name,start_local_date,start_minute,end_minute) VALUES(30,'hidden meeting','2026-01-01',600,660)",
    );
    await db.customStatement(
      "INSERT INTO meeting_occurrences(id,meeting_id,local_date,start_minute,end_minute) VALUES(31,30,'2026-01-02',600,660)",
    );
    await db.customStatement(
      "INSERT INTO meeting_attendances(occurrence_id,period_id) VALUES(31,1)",
    );
    await db.customStatement(
      "INSERT INTO meeting_memories(id,occurrence_id,period_id,period_resolved,body) VALUES(32,31,1,1,'memory')",
    );
    for (final (id, column, owner) in [
      ('f' * 32, 'survival_note_id', 11),
      ('b' * 32, 'meeting_memory_id', 32),
    ]) {
      await db.customStatement(
        "INSERT INTO voice_memos(memo_id,$column,created_at_utc,duration_ms,byte_length,state) VALUES(?,?,1,1000,4,'ready')",
        [id, owner],
      );
    }
    await db.customStatement(
      "INSERT INTO style_settings(id,revision,payload) VALUES(1,2,?)",
      [StyleDefinitions.defaults().encode()],
    );
    final draft = onboarding.OnboardingDraft(
      periodId: 1,
      date: DateTime(2026, 1, 1),
      motivation: 'draft motivation',
      modules: {},
      sponsorName: '',
      sponsorPhone: '',
      completed: false,
      baseline: {},
      dirty: {},
    );
    await db.customStatement(
      "INSERT INTO onboarding_drafts(id,payload) VALUES(1,?)",
      [draft.encode()],
    );
    await db.customStatement(
      "INSERT INTO artwork_overrides(role,filename,revision) VALUES('dashboard.default','artwork-1-1.img','1-1')",
    );
    await Directory('${root.path}/artwork').create();
    await File('${root.path}/artwork/artwork-1-1.img').writeAsBytes([4, 5]);
  }
  await db.close();
  await Directory('${root.path}/voice').create();
  for (final id in old ? ['c' * 32] : ['a' * 32, 'b' * 32, 'f' * 32]) {
    await File('${root.path}/voice/$id.m4a').writeAsBytes([1, 2, 3, 4]);
  }
}

SqliteBackupSnapshotRepository repository(Directory root) =>
    SqliteBackupSnapshotRepository(
      root,
      syncPath: (_, _) async {},
      workspace: FileBackupWorkspace(
        '${root.parent.parent.path}/validation-work',
        SnapshotFiles('${root.parent.parent.path}/validation-work'),
      ),
    );

class SnapshotFiles implements BackupFiles {
  SnapshotFiles(this.root);
  final String root;
  @override
  Future<String> privateRoot() async => root;
  @override
  Future<int> availableBytes() async => 1 << 40;
  @override
  Future<String?> pickBackup() async => null;
  @override
  Future<bool> saveBackup(String completeEncryptedPath) async => true;
  @override
  Future<void> syncPath(String path, {bool directory = false}) async {}
}
