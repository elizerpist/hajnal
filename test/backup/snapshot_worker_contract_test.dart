import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'heavy SQLite snapshot and validation stay behind path-only isolate launchers',
    () {
      const data = 'lib/features/backup/data';
      final repository = File(
        '$data/backup_snapshot_repository.dart',
      ).readAsStringSync();
      final worker = File(
        '$data/backup_snapshot_worker.dart',
      ).readAsStringSync();
      expect(repository, contains('await runBackupMaterialization('));
      expect(repository, contains('await runBackupValidation('));
      for (final operation in [
        'VACUUM',
        'PRAGMA',
        '_redact(',
        'validateBackupDatabase(',
        'NativeDatabase(',
        'HajnalDatabase(',
      ]) {
        expect(repository, isNot(contains(operation)), reason: operation);
      }
      final compact = worker
          .replaceAll(RegExp(r'\s+'), '')
          .replaceAll(',)', ')');
      expect(RegExp(r'Isolate\.run\(').allMatches(compact).length, 2);
      expect(
        compact,
        contains(
          'runBackupMaterialization(StringsourceDirectory,StringoutputDirectory,boolportable)=>Isolate.run(()=>_materializeSnapshot(sourceDirectory,outputDirectory,portable)',
        ),
      );
      expect(
        compact,
        contains(
          'runBackupValidation(Stringdirectory,StringcanonicalPath,boolportable,boolcurrent)=>Isolate.run(()=>_validateSnapshot(directory,canonicalPath,portable,current)',
        ),
      );
      for (final rootState in [
        'this.',
        'BackupWorkspace',
        'MethodChannel',
        'syncPath',
        'workspace.',
      ]) {
        expect(worker, isNot(contains(rootState)), reason: rootState);
      }
      expect(worker, contains("source.execute('VACUUM INTO ?'"));
      expect(worker, contains('await validateBackupDatabase('));
      expect(worker, contains('voiceMemoCleanupTriggerSql'));
      expect(worker, contains('hajnalDatabaseSchemaVersion'));
      expect(worker, contains('HistoryScrollFixture.periodId'));
      expect(worker, isNot(contains('CREATE TRIGGER voice_memo_cleanup')));
      expect(worker, isNot(contains('-20250101')));
      expect(repository, contains('await workspace.createJob()'));
      expect(repository, contains('await workspace.deleteJob(validationJob)'));
    },
  );
}
