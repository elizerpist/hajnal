import 'dart:io';
import 'dart:convert';
import 'package:drift/native.dart';
import 'package:hajnal/core/database/history_scroll_fixture.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/app_lock/data/lock_repository.dart';
import 'package:hajnal/features/app_lock/data/pin_hasher.dart';
import 'package:hajnal/features/app_lock/domain/lock_policy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';
import 'package:hajnal/features/app_lock/application/lock_store.dart';
import 'package:hajnal/features/backup/application/backup_ports.dart';
import 'package:hajnal/features/backup/application/backup_service.dart';
import 'package:hajnal/features/backup/data/backup_archive.dart';
import 'package:hajnal/features/backup/data/backup_key_store.dart';
import 'package:hajnal/features/backup/data/backup_workspace.dart';
import 'package:hajnal/features/backup/data/backup_snapshot_repository.dart';
import 'snapshot_repository_test.dart' show seed;
import 'backup_service_test.dart' show Runtime;

class Secrets implements SecretStore {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

class DiskFiles implements BackupFiles {
  DiskFiles(this.root, this.transfer);
  final String root, transfer;
  @override
  Future<String> privateRoot() async => root;
  @override
  Future<int> availableBytes() async => 1 << 40;
  @override
  Future<String?> pickBackup() async =>
      (await File(transfer).copy('$root/import-${'f' * 32}.hajnalbak')).path;
  @override
  Future<bool> saveBackup(String path) async {
    await File(path).copy(transfer);
    return true;
  }

  @override
  Future<void> syncPath(String path, {bool directory = false}) async {
    if (!directory) {
      final file = await File(path).open(mode: FileMode.append);
      try {
        await file.flush();
      } finally {
        await file.close();
      }
    }
  }
}

void main() {
  late Directory sandbox, source, target;
  late DiskFiles files;
  late FileBackupWorkspace workspace;
  late SqliteBackupSnapshotRepository repo;
  late DeviceBackupKeyStore keys;
  late Secrets secrets;
  late BackupService service;
  final archive = SodiumBackupArchive();
  setUp(() async {
    sandbox = await Directory.systemTemp.createTemp('hajnal-restart-');
    source = await Directory(
      '${sandbox.path}/android/data',
    ).create(recursive: true);
    target = await Directory(
      '${sandbox.path}/ios/data',
    ).create(recursive: true);
    await seed(source);
    await seed(target, old: true);
    final work = await Directory(
      '${target.path}/hajnal_backup',
    ).create(recursive: true);
    files = DiskFiles(work.path, '${sandbox.path}/transfer.hajnalbak');
    workspace = FileBackupWorkspace(work.path, files);
    repo = SqliteBackupSnapshotRepository(
      target,
      workspace: workspace,
      syncPath: (path, directory) async {
        // Native sync also opens the parent; Android denies the sandbox's parent.
        final parent = p.dirname(path);
        final appSandbox = target.parent.path;
        if (parent != appSandbox && !p.isWithin(appSandbox, parent)) {
          throw FileSystemException(
            'Permission denied outside app sandbox',
            parent,
            const OSError('Permission denied', 13),
          );
        }
        await files.syncPath(path, directory: directory);
      },
    );
    secrets = Secrets();
    keys = DeviceBackupKeyStore(secrets);
    service = BackupService(
      archive: archive,
      snapshots: repo,
      files: files,
      keys: keys,
      workspace: workspace,
      runtime: Runtime(),
    );
    final exportWork = await Directory(
      '${sandbox.path}/android/no-backup',
    ).create(recursive: true);
    final exportFiles = DiskFiles(exportWork.path, files.transfer);
    final sourceWorkspace = FileBackupWorkspace(exportWork.path, exportFiles);
    final exporter = BackupService(
      archive: archive,
      snapshots: SqliteBackupSnapshotRepository(
        source,
        workspace: sourceWorkspace,
        syncPath: (p, d) => exportFiles.syncPath(p, directory: d),
      ),
      files: exportFiles,
      keys: DeviceBackupKeyStore(Secrets()),
      workspace: sourceWorkspace,
      runtime: Runtime(),
    );
    expect(await exporter.export('00123456'), isTrue);
  });
  tearDown(() => sandbox.delete(recursive: true));

  List<int> periods() {
    final db = sqlite3.open('${target.path}/hajnal.sqlite');
    try {
      return db
          .select('SELECT id FROM recovery_periods ORDER BY id')
          .map((r) => r['id'] as int)
          .toList();
    } finally {
      db.dispose();
    }
  }

  test(
    'export restores after reinstall with fresh DB and secrets inside Android sandbox',
    () async {
      for (final entity in await target.list().toList()) {
        if (entity.path != files.root) {
          await entity.delete(recursive: true);
        }
      }
      final fresh = HajnalDatabase(
        NativeDatabase(File('${target.path}/hajnal.sqlite')),
      );
      try {
        await HistoryScrollFixture.install(fresh, target);
      } finally {
        await fresh.close();
      }
      expect(secrets.values, isEmpty);
      expect(periods(), [HistoryScrollFixture.periodId]);
      await service.pickImport();
      expect((await service.inspect('00123456')).counts['recovery_periods'], 2);
      expect(periods(), [HistoryScrollFixture.periodId]);
      await service.restore();
      expect(periods(), [1, 2]);
      expect(await File('${target.path}/voice/${'a' * 32}.m4a').readAsBytes(), [
        1,
        2,
        3,
        4,
      ]);
      final reopened = HajnalDatabase(
        NativeDatabase(File('${target.path}/hajnal.sqlite')),
      );
      try {
        final lock = await LockRepository(
          reopened,
          secrets,
          PinHasher(),
        ).read();
        expect(lock.mode, LockMode.off);
        expect(lock.slot, isNull);
        await HistoryScrollFixture.install(reopened, target);
        expect(periods(), [1, 2]);
      } finally {
        await reopened.close();
      }
      expect(await workspace.readJournal(), isNull);
      expect(await Directory(files.root).list().toList(), isEmpty);
      expect(secrets.values.keys, [DeviceBackupKeyStore.keyName]);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    'real encrypted Android to independent iOS root replaces twice and preserves target secrets',
    () async {
      secrets.values['local-only'] = 'target-secret';
      await File(
        '${target.path}/${HistoryScrollFixture.markerName}',
      ).writeAsString('1');
      final slot = 'lock-${'d' * 32}';
      secrets.values[slot] = jsonEncode({
        'version': 1,
        'mode': 1,
        'salt': base64Encode(List.filled(16, 1)),
        'hash': base64Encode(List.filled(32, 2)),
      });
      final targetDb = sqlite3.open('${target.path}/hajnal.sqlite');
      targetDb.execute(
        'UPDATE lock_settings SET mode=1,credential_slot=?,failed_attempts=2,retry_deadline=12,retry_boot=? WHERE id=1',
        [slot, 'target-boot'],
      );
      targetDb.dispose();
      for (var i = 0; i < 2; i++) {
        await service.pickImport();
        final preview = await service.inspect('00123456');
        expect(preview.counts['recovery_periods'], 2);
        expect(periods(), i == 0 ? [99] : [1, 2]);
        await service.restore();
        expect(periods(), [1, 2]);
        expect(
          await File('${target.path}/voice/${'a' * 32}.m4a').readAsBytes(),
          [1, 2, 3, 4],
        );
        expect(
          await File('${target.path}/voice/${'c' * 32}.m4a').exists(),
          isFalse,
        );
        expect(await workspace.readJournal(), isNull);
        final reopened = HajnalDatabase(
          NativeDatabase(File('${target.path}/hajnal.sqlite')),
        );
        try {
          expect(
            await File(
              '${target.path}/${HistoryScrollFixture.markerName}',
            ).exists(),
            isTrue,
          );
          await HistoryScrollFixture.install(reopened, target);
          expect(periods(), [1, 2]);
          final lock = await LockRepository(
            reopened,
            secrets,
            PinHasher(),
          ).read();
          expect(lock.mode, LockMode.pin);
          expect(lock.slot, slot);
          expect(lock.retry.attempts, 2);
        } finally {
          await reopened.close();
        }
      }
      expect(secrets.values['local-only'], 'target-secret');
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
  for (final phase in [
    'staged',
    'rollback-verified',
    'prepared',
    'files-replaced',
    'recovered',
    'reopened-valid',
  ]) {
    test(
      'new process reads durable $phase journal and retains rollback until reopened',
      () async {
        await service.pickImport();
        await service.inspect('00123456');
        final job = (await workspace.readJournal())!.job;
        final key = await keys.rollbackKey();
        try {
          if (phase != 'staged') {
            final previous = await repo.snapshot(
              workspace.path(job, 'previous'),
              portable: false,
            );
            await archive.encrypt(
              previous,
              workspace.path(job, 'rollback.hajnalbak'),
              key: key,
            );
          }
          if (phase == 'files-replaced' || phase == 'reopened-valid') {
            await repo.keepTargetLocalState(workspace.path(job, 'staged'));
            await repo.replace(workspace.path(job, 'staged'));
          }
          if (phase == 'prepared') {
            // A kill between owned-file operations leaves an intentionally mixed generation.
            await File('${target.path}/hajnal.sqlite').delete();
            await File(
              '${workspace.path(job, 'staged')}/hajnal.sqlite',
            ).copy('${target.path}/hajnal.sqlite');
          }
          await workspace.writeJournal(RestoreJournal(job, phase));
          final restarted = BackupService(
            archive: archive,
            snapshots: repo,
            files: files,
            keys: DeviceBackupKeyStore(secrets),
            workspace: FileBackupWorkspace(files.root, files),
            runtime: Runtime(),
          );
          await restarted.recover();
          expect(periods(), phase == 'reopened-valid' ? [1, 2] : [99]);
          if (phase != 'staged') {
            expect(await workspace.readJournal(), isNotNull);
            expect(
              await File(workspace.path(job, 'rollback.hajnalbak')).exists(),
              isTrue,
            );
            await restarted.completeRecovery();
          }
          expect(await workspace.readJournal(), isNull);
          expect(
            await Directory(workspace.jobDirectory(job)).exists(),
            isFalse,
          );
        } finally {
          key.fillRange(0, key.length, 0);
        }
      },
    );
  }
  test(
    'wrong PIN keeps original DB; reset erases recovery, separate key and abandoned plaintext',
    () async {
      final before = await File('${target.path}/hajnal.sqlite').readAsBytes();
      await service.pickImport();
      await expectLater(
        service.inspect('00123457'),
        throwsA(isA<BackupProblem>()),
      );
      expect(await File('${target.path}/hajnal.sqlite').readAsBytes(), before);
      final key = await keys.rollbackKey();
      key.fillRange(0, key.length, 0);
      final job = await workspace.createJob();
      await Directory(workspace.path(job, 'staged')).create();
      await File(
        '${workspace.path(job, 'staged')}/private.txt',
      ).writeAsString('synthetic');
      await workspace.writeJournal(RestoreJournal(job, 'prepared'));
      await workspace.erase();
      await keys.clear();
      expect(await workspace.readJournal(), isNull);
      expect(await keys.existingRollbackKey(), isNull);
      expect(await Directory(files.root).list().toList(), isEmpty);
    },
  );
}
