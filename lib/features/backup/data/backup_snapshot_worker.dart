import '../../../core/database/history_scroll_fixture.dart'
    show HistoryScrollFixture;
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';
import '../../../core/database/hajnal_database.dart';
import '../application/backup_ports.dart';
import 'backup_snapshot_files.dart';
import 'backup_snapshot_validator.dart';
import 'backup_sqlite_rows.dart';

// Top-level launchers capture only paths and flags, never repository/platform state.
Future<Set<String>> runBackupMaterialization(
  String sourceDirectory,
  String outputDirectory,
  bool portable,
) => Isolate.run(
  () => _materializeSnapshot(sourceDirectory, outputDirectory, portable),
  debugName: 'backup-snapshot',
);

Future<BackupSummary> runBackupValidation(
  String directory,
  String canonicalPath,
  bool portable,
  bool current,
) => Isolate.run(
  () => _validateSnapshot(directory, canonicalPath, portable, current),
  debugName: 'backup-validation',
);

Future<Set<String>> _materializeSnapshot(
  String sourceDirectory,
  String outputDirectory,
  bool portable,
) async {
  final sourcePath = p.join(sourceDirectory, backupDatabaseName);
  if (await FileSystemEntity.type(sourcePath, followLinks: false) !=
      FileSystemEntityType.file) {
    throw const BackupProblem(BackupFailure.storage);
  }
  final source = sqlite3.open(sourcePath, mode: OpenMode.readOnly);
  try {
    // SQLite materializes one consistent generation, including committed WAL.
    source.execute('VACUUM INTO ?', [
      p.join(outputDirectory, backupDatabaseName),
    ]);
  } finally {
    source.dispose();
  }
  final db = sqlite3.open(p.join(outputDirectory, backupDatabaseName));
  late Set<String> references;
  try {
    if (portable) _redact(db);
    references = await validateBackupMedia(
      db,
      Directory(sourceDirectory),
      portable: portable,
    );
    if (portable) {
      db.execute('VACUUM'); // Remove redacted secrets from free pages.
    }
  } finally {
    db.dispose();
  }
  return references;
}

Future<BackupSummary> _validateSnapshot(
  String directory,
  String canonicalPath,
  bool portable,
  bool current,
) async {
  final staged = Directory(directory);
  Future<List<String>> inventory() async {
    if (current) return (await backupOwnedInventory(staged)).toList();
    return backupInventory(staged, portable: portable);
  }

  await inventory();
  final file = File(p.join(directory, backupDatabaseName));
  if (await FileSystemEntity.type(file.path, followLinks: false) !=
      FileSystemEntityType.file) {
    throw const BackupProblem(BackupFailure.invalidPackage);
  }
  var db = sqlite3.open(file.path, mode: OpenMode.readOnly);
  try {
    db.execute('PRAGMA trusted_schema=OFF');
    final version =
        db.select('PRAGMA user_version').single.values.single as int;
    if (version > hajnalDatabaseSchemaVersion) {
      throw const BackupProblem(BackupFailure.unsupportedVersion);
    }
    if (version < 1 || (current && version != hajnalDatabaseSchemaVersion)) {
      throw const BackupProblem(BackupFailure.invalidPackage);
    }
    if (db
            .select('PRAGMA integrity_check')
            .any((r) => r.values.single != 'ok') ||
        hasBackupRow(db, 'PRAGMA foreign_key_check')) {
      throw const BackupProblem(BackupFailure.invalidPackage);
    }
    _safeSchema(db);
    if (version < hajnalDatabaseSchemaVersion) {
      db.dispose();
      final migrator = HajnalDatabase(NativeDatabase(file));
      try {
        await migrator.customSelect('SELECT 1').get();
      } finally {
        await migrator.close();
        db = sqlite3.open(file.path, mode: OpenMode.readOnly);
      }
      db.execute('PRAGMA trusted_schema=OFF');
    }
    final counts = await validateBackupDatabase(
      db,
      canonicalPath,
      portable: portable,
    );
    final referenced = await validateBackupMedia(
      db,
      staged,
      portable: portable,
    );
    final files = await inventory();
    if (portable &&
        (files.length != referenced.length || !referenced.containsAll(files))) {
      throw const BackupProblem(BackupFailure.invalidPackage);
    }
    var bytes = 0;
    for (final name in files) {
      bytes += await File(p.join(directory, name)).length();
    }
    return BackupSummary(
      createdAt: DateTime.now().toUtc(),
      schemaVersion: hajnalDatabaseSchemaVersion,
      counts: counts,
      totalBytes: bytes,
      portable: portable,
    );
  } finally {
    db.dispose();
  }
}

void _safeSchema(Database db) {
  const expected = voiceMemoCleanupTriggerSql;
  String normalize(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), '')
      .replaceAll('ifnotexists', '');
  visitBackupRows(
    db,
    "SELECT type,name,sql FROM sqlite_master WHERE type IN ('view','trigger')",
    (row) {
      if (row['type'] != 'trigger' ||
          row['name'] != 'voice_memo_cleanup' ||
          normalize(row['sql'] as String) != normalize(expected)) {
        throw const BackupProblem(BackupFailure.invalidPackage);
      }
    },
  );
  if (hasBackupRow(
    db,
    "SELECT name FROM sqlite_master WHERE type='table' AND upper(sql) LIKE '%VIRTUAL TABLE%'",
  )) {
    throw const BackupProblem(BackupFailure.invalidPackage);
  }
}

void _redact(Database db) {
  const period = HistoryScrollFixture.periodId;
  db.execute('PRAGMA foreign_keys=OFF');
  db.execute('BEGIN IMMEDIATE');
  try {
    final fixtureNotes = db
        .select('SELECT id FROM survival_notes WHERE period_id=?', [period])
        .map((r) => r['id'])
        .toSet();
    visitBackupRows(db, 'SELECT id,payload FROM survival_sessions', (row) {
      final payload =
          jsonDecode(row['payload'] as String) as Map<String, dynamic>;
      if (fixtureNotes.contains(payload['savedNoteId']) ||
          fixtureNotes.contains(payload['draftNoteId'])) {
        db.execute('DELETE FROM survival_sessions WHERE id=?', [row['id']]);
      }
    });
    visitBackupRows(db, 'SELECT id,payload FROM onboarding_drafts', (row) {
      if ((jsonDecode(row['payload'] as String) as Map)['periodId'] == period) {
        db.execute('DELETE FROM onboarding_drafts WHERE id=?', [row['id']]);
      }
    });
    db.execute(
      'DELETE FROM voice_memos WHERE reflection_id IN (SELECT id FROM daily_reflections WHERE period_id=?) OR survival_note_id IN (SELECT id FROM survival_notes WHERE period_id=?) OR meeting_memory_id IN (SELECT id FROM meeting_memories WHERE period_id=?)',
      [period, period, period],
    );
    db.execute(
      'DELETE FROM reflection_practice_answers WHERE reflection_id IN (SELECT id FROM daily_reflections WHERE period_id=?)',
      [period],
    );
    for (final table in [
      'daily_reflections',
      'practice_entries',
      'survival_notes',
      'meeting_attendances',
      'meeting_memories',
    ]) {
      db.execute('DELETE FROM "$table" WHERE period_id=?', [period]);
    }
    db.execute('DELETE FROM sponsor_topics WHERE discussed_period_id=?', [
      period,
    ]);
    db.execute('DELETE FROM recovery_periods WHERE id=?', [period]);
    db.execute("DELETE FROM voice_memos WHERE state!='ready'");
    db.execute('DELETE FROM voice_cleanup');
    db.execute('DELETE FROM lock_settings');
    db.execute('INSERT INTO lock_settings(id,mode) VALUES(1,0)');
    db.execute('COMMIT');
  } catch (_) {
    db.execute('ROLLBACK');
    rethrow;
  } finally {
    db.execute('PRAGMA foreign_keys=ON');
  }
}
