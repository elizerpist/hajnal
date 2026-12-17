import '../../../core/database/history_scroll_fixture.dart'
    show HistoryScrollFixture;
import 'dart:convert';
import 'dart:io';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';
import '../../../core/database/hajnal_database.dart'
    hide OnboardingDraft, SurvivalSession;
import '../../../core/theme/domain/style_definitions.dart';
import '../../onboarding/application/onboarding_draft.dart';
import '../../panic/domain/survival_session.dart';
import '../application/backup_ports.dart';
import 'backup_snapshot_files.dart';
import 'backup_sqlite_rows.dart';

/// Validates against the app's actual schema, including its CHECK/UNIQUE rules.
Future<Map<String, int>> validateBackupDatabase(
  Database source,
  String canonicalPath, {
  required bool portable,
}) async {
  if (source
          .select('PRAGMA integrity_check')
          .any((r) => r.values.single != 'ok') ||
      hasBackupRow(source, 'PRAGMA foreign_key_check')) {
    throw const BackupProblem(BackupFailure.invalidPackage);
  }
  final reference = HajnalDatabase(NativeDatabase.memory());
  final canonical = sqlite3.open(canonicalPath);
  try {
    canonical.execute('PRAGMA journal_mode=OFF');
    canonical.execute('PRAGMA temp_store=FILE');
    canonical.execute('PRAGMA cache_size=-2048');
    final objects = await reference
        .customSelect(
          "SELECT type,name,sql FROM sqlite_master WHERE name NOT LIKE 'sqlite_%' AND sql IS NOT NULL",
        )
        .get();
    final tableNames = objects
        .where((r) => r.read<String>('type') == 'table')
        .map((r) => r.read<String>('name'))
        .toSet();
    final actualTables = <String>{};
    visitBackupRows(
      source,
      "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'",
      (row) {
        final name = row['name'] as String;
        if (!tableNames.contains(name)) {
          throw const BackupProblem(BackupFailure.invalidPackage);
        }
        actualTables.add(name);
      },
    );
    if (actualTables.length != tableNames.length ||
        !actualTables.containsAll(tableNames)) {
      throw const BackupProblem(BackupFailure.invalidPackage);
    }
    for (final row in objects.where(
      (r) => r.read<String>('type') != 'trigger',
    )) {
      canonical.execute(row.read<String>('sql'));
    }
    final allowedTriggers = {
      for (final row in objects.where(
        (r) => r.read<String>('type') == 'trigger',
      ))
        row.read<String>('name'): _sql(row.read<String>('sql')),
    };
    visitBackupRows(
      source,
      "SELECT type,name,sql FROM sqlite_master WHERE type IN ('view','trigger')",
      (row) {
        if (row['type'] != 'trigger' ||
            allowedTriggers[row['name']] != _sql(row['sql'] as String)) {
          throw const BackupProblem(BackupFailure.invalidPackage);
        }
      },
    );
    final counts = <String, int>{};
    canonical.execute('BEGIN');
    for (final table in tableNames) {
      final expected = canonical.select('PRAGMA table_info("$table")');
      final actual = source.select('PRAGMA table_info("$table")');
      if (actual.length != expected.length) {
        throw const BackupProblem(BackupFailure.invalidPackage);
      }
      final actualColumns = {
        for (final column in actual) column['name']: column,
      };
      for (final column in expected) {
        final matching = actualColumns[column['name']];
        if (matching == null) {
          throw const BackupProblem(BackupFailure.invalidPackage);
        }
        for (final field in ['type', 'notnull', 'pk']) {
          if (matching[field] != column[field]) {
            throw const BackupProblem(BackupFailure.invalidPackage);
          }
        }
      }
      counts[table] = 0;
      final columns = expected.map((r) => '"${r['name']}"').join(',');
      final statement = canonical.prepare(
        'INSERT INTO "$table" ($columns) VALUES (${List.filled(expected.length, '?').join(',')})',
      );
      try {
        visitBackupRows(source, 'SELECT * FROM "$table"', (row) {
          counts[table] = counts[table]! + 1;
          // SQLite affinity alone accepts text in integer columns.
          for (final column in expected) {
            final value = row[column['name']];
            if (value != null &&
                ((column['type'] == 'INTEGER' && value is! int) ||
                    (column['type'] == 'TEXT' && value is! String))) {
              throw const BackupProblem(BackupFailure.invalidPackage);
            }
          }
          statement.execute(
            expected.map((column) => row[column['name']]).toList(),
          );
        });
      } finally {
        statement.dispose();
      }
    }
    if (hasBackupRow(canonical, 'PRAGMA foreign_key_check')) {
      throw const BackupProblem(BackupFailure.invalidPackage);
    }
    _settings(canonical, portable: portable);
    _identities(canonical, portable: portable);
    // Publish only the app-owned schema; source constraints may have been removed.
    final autoTables = {
      for (final row in objects.where(
        (r) =>
            r.read<String>('type') == 'table' &&
            r.read<String>('sql').toUpperCase().contains('AUTOINCREMENT'),
      ))
        row.read<String>('name'),
    };
    final sequences = <String>{};
    visitBackupRows(source, 'SELECT name,seq FROM sqlite_sequence', (row) {
      final name = row['name'];
      final sequence = row['seq'];
      if (name is! String ||
          !autoTables.contains(name) ||
          !sequences.add(name) ||
          sequence is! int ||
          sequence < 0) {
        throw const BackupProblem(BackupFailure.invalidPackage);
      }
      canonical.execute(
        'INSERT INTO sqlite_sequence(name,seq) SELECT ?,? WHERE NOT EXISTS(SELECT 1 FROM sqlite_sequence WHERE name=?)',
        [name, sequence, name],
      );
      canonical.execute(
        'UPDATE sqlite_sequence SET seq=MAX(seq,?) WHERE name=?',
        [sequence, name],
      );
    });
    for (final row in objects.where(
      (r) => r.read<String>('type') == 'trigger',
    )) {
      canonical.execute(row.read<String>('sql'));
    }
    canonical.execute('PRAGMA user_version=$hajnalDatabaseSchemaVersion');
    canonical.execute('COMMIT');
    return counts;
  } finally {
    canonical.dispose();
    await reference.close();
  }
}

String _sql(String value) => value
    .toLowerCase()
    .replaceAll(RegExp(r'\s+'), '')
    .replaceAll('ifnotexists', '');

void _settings(Database db, {required bool portable}) {
  for (final table in [
    'lock_settings',
    'onboarding_profiles',
    'onboarding_drafts',
    'style_settings',
    'sponsor_contacts',
    'water_game',
  ]) {
    if (hasBackupRow(db, 'SELECT id FROM "$table" WHERE id != 1') ||
        db.select('SELECT id FROM "$table" LIMIT 2').length > 1) {
      throw const BackupProblem(BackupFailure.invalidPackage);
    }
  }
  if (db.select('SELECT id FROM water_game').length != 1) {
    throw const BackupProblem(BackupFailure.invalidPackage);
  }
  final locks = db.select('SELECT * FROM lock_settings');
  if (locks.length != 1) {
    throw const BackupProblem(BackupFailure.invalidPackage);
  }
  final lock = locks.single;
  final mode = lock['mode'] as int;
  if (mode < 0 ||
      mode > 3 ||
      (lock['failed_attempts'] as int) < 0 ||
      (lock['retry_deadline'] as int) < 0 ||
      (mode == 0
          ? lock['credential_slot'] != null
          : !RegExp(
              r'^lock-[a-f0-9]{32}$',
            ).hasMatch(lock['credential_slot'] as String? ?? ''))) {
    throw const BackupProblem(BackupFailure.invalidPackage);
  }
  if (portable &&
      (mode != 0 ||
          lock['failed_attempts'] != 0 ||
          lock['retry_deadline'] != 0 ||
          lock['retry_boot'] != '')) {
    throw const BackupProblem(BackupFailure.invalidPackage);
  }
  for (final row in db.select('SELECT * FROM onboarding_profiles')) {
    if ((row['modules'] as int) < 0 || (row['modules'] as int) > 15) {
      throw const BackupProblem(BackupFailure.invalidPackage);
    }
  }
  visitBackupRows(db, 'SELECT * FROM style_settings', (row) {
    if ((row['revision'] as int) < 0) {
      throw const BackupProblem(BackupFailure.invalidPackage);
    }
    StyleDefinitions.decode(row['payload'] as String);
  });
  visitBackupRows(db, 'SELECT payload FROM onboarding_drafts', (row) {
    final draft = OnboardingDraft.decode(row['payload'] as String);
    if (draft.periodId != null &&
        !hasBackupRow(db, 'SELECT id FROM recovery_periods WHERE id=?', [
          draft.periodId,
        ])) {
      throw const BackupProblem(BackupFailure.invalidPackage);
    }
  });
  visitBackupRows(db, 'SELECT payload FROM survival_sessions', (row) {
    final payload =
        jsonDecode(row['payload'] as String) as Map<String, dynamic>;
    final session = SurvivalSession.fromJson(payload);
    for (final id in [session.savedNoteId, session.draftNoteId]) {
      if (id != null &&
          !hasBackupRow(db, 'SELECT id FROM survival_notes WHERE id=?', [id])) {
        throw const BackupProblem(BackupFailure.invalidPackage);
      }
    }
  });
}

void _identities(Database db, {required bool portable}) {
  for (final table in [
    'recovery_periods',
    'survival_notes',
    'practice_cards',
    'daily_reflections',
    'practice_entries',
    'meetings',
    'meeting_occurrences',
    'meeting_memories',
    'sponsor_topics',
    'sponsor_backup_contacts',
    'sponsor_appointments',
  ]) {
    final invalid = portable ? 'id <= 0' : 'id = 0';
    if (hasBackupRow(db, 'SELECT id FROM "$table" WHERE $invalid')) {
      throw const BackupProblem(BackupFailure.invalidPackage);
    }
  }
  for (final table in [
    'recovery_periods',
    'daily_reflections',
    'practice_entries',
    'meetings',
    'meeting_occurrences',
    'sponsor_appointments',
  ]) {
    final column = table == 'recovery_periods' || table == 'meetings'
        ? 'start_local_date'
        : 'local_date';
    visitBackupRows(db, 'SELECT "$column" FROM "$table"', (row) {
      _date(row[column] as String);
    });
  }
  visitBackupRows(
    db,
    'SELECT local_date FROM survival_notes WHERE local_date IS NOT NULL',
    (row) {
      _date(row['local_date'] as String);
    },
  );
  if (hasBackupRow(
        db,
        "SELECT id FROM practice_cards WHERE status NOT IN ('active','paused')",
      ) ||
      hasBackupRow(
        db,
        "SELECT memo_id FROM voice_memos WHERE state NOT IN ('ready','starting','pending') OR duration_ms<0 OR byte_length<0 OR (state='ready' AND duration_ms=0)",
      )) {
    throw const BackupProblem(BackupFailure.invalidPackage);
  }
  if (portable &&
      (db.select('SELECT id FROM recovery_periods WHERE id=?', [
            HistoryScrollFixture.periodId,
          ]).isNotEmpty ||
          hasBackupRow(
            db,
            "SELECT memo_id FROM voice_memos WHERE state!='ready'",
          ) ||
          hasBackupRow(db, 'SELECT memo_id FROM voice_cleanup'))) {
    throw const BackupProblem(BackupFailure.invalidPackage);
  }
  visitBackupRows(db, 'SELECT * FROM voice_memos', (row) {
    if (!RegExp(r'^[0-9a-f]{32}$').hasMatch(row['memo_id'] as String) ||
        [
              row['reflection_id'],
              row['meeting_memory_id'],
              row['survival_note_id'],
            ].where((v) => v != null).length !=
            1) {
      throw const BackupProblem(BackupFailure.invalidPackage);
    }
  });
  visitBackupRows(db, 'SELECT memo_id FROM voice_cleanup', (row) {
    if (!RegExp(r'^[0-9a-f]{32}$').hasMatch(row['memo_id'] as String)) {
      throw const BackupProblem(BackupFailure.invalidPackage);
    }
  });
}

void _date(String text) {
  final date = DateTime.tryParse(text);
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text) ||
      date == null ||
      date.toIso8601String().substring(0, 10) != text) {
    throw const BackupProblem(BackupFailure.invalidPackage);
  }
}

Future<Set<String>> validateBackupMedia(
  Database db,
  Directory directory, {
  required bool portable,
}) async {
  final referenced = <String>{backupDatabaseName};
  await visitBackupRowsAsync(
    db,
    "SELECT * FROM voice_memos WHERE state='ready'",
    (row) async {
      final name = 'voice/${row['memo_id']}.m4a';
      if (!isBackupFilePath(name, portable: portable)) {
        throw const BackupProblem(BackupFailure.invalidPackage);
      }
      if (await FileSystemEntity.type(
            p.join(directory.path, 'voice'),
            followLinks: false,
          ) !=
          FileSystemEntityType.directory) {
        throw const BackupProblem(BackupFailure.invalidPackage);
      }
      await backupReadable(
        File(p.join(directory.path, name)),
        exact: row['byte_length'] as int,
      );
      referenced.add(name);
    },
  );
  await visitBackupRowsAsync(db, 'SELECT * FROM artwork_overrides', (
    row,
  ) async {
    final name = 'artwork/${row['filename']}';
    if (row['role'] != 'dashboard.default' ||
        row['revision'] is! String ||
        (row['revision'] as String).isEmpty ||
        !isBackupFilePath(name, portable: true)) {
      throw const BackupProblem(BackupFailure.invalidPackage);
    }
    if (await FileSystemEntity.type(
          p.join(directory.path, 'artwork'),
          followLinks: false,
        ) !=
        FileSystemEntityType.directory) {
      throw const BackupProblem(BackupFailure.invalidPackage);
    }
    await backupReadable(
      File(p.join(directory.path, name)),
      maximum: 8 * 1024 * 1024,
    );
    referenced.add(name);
  });
  return referenced;
}
