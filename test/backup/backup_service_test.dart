import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/backup/application/backup_ports.dart';
import 'package:hajnal/features/backup/application/backup_service.dart';

class Workspace implements BackupWorkspace {
  RestoreJournal? journal;
  final deleted = <String>[];
  int sequence = 0;
  @override
  Future<String> createJob() async =>
      (sequence++).toRadixString(16).padLeft(32, '0');
  @override
  String path(String job, String name) => '$job/$name';
  @override
  String jobDirectory(String job) => job;
  @override
  Future<RestoreJournal?> readJournal() async => journal;
  @override
  Future<void> writeJournal(RestoreJournal value) async {
    journal = value;
  }

  @override
  Future<void> clearJournal() async {
    journal = null;
  }

  @override
  Future<void> deleteJob(String job) async {
    deleted.add(job);
  }

  @override
  Future<void> cleanAbandoned({String? keepJob}) async {}
  @override
  Future<void> erase() async {
    journal = null;
  }

  @override
  Future<int> fileBytes(String path) async => 100;
  @override
  Future<void> deleteImport(String path) async {}
}

BackupSummary summary(bool portable) => BackupSummary(
  createdAt: DateTime.utc(2026),
  schemaVersion: 25,
  counts: {'recovery_periods': 2},
  totalBytes: 100,
  portable: portable,
);

class Snapshots implements BackupSnapshots {
  final writes = <String>[];
  bool failNew = false;
  @override
  Future<int> estimateBytes() async => 100;
  @override
  Future<void> validateCurrent() async {}
  @override
  Future<BackupSnapshot> snapshot(
    String path, {
    required bool portable,
  }) async => BackupSnapshot(
    directory: path,
    files: ['hajnal.sqlite'],
    summary: summary(portable),
  );
  @override
  Future<BackupSummary> validate(String path, {required bool portable}) async =>
      summary(portable);
  @override
  Future<void> keepTargetLocalState(String path) async {
    writes.add('lock');
  }

  @override
  Future<void> replace(String path) async {
    writes.add(path);
    if (failNew && path.endsWith('/staged')) throw StateError('write');
  }
}

class Archive implements BackupArchive {
  bool invalid = false;
  @override
  Future<void> encrypt(
    BackupSnapshot source,
    String output, {
    String? pin,
    Uint8List? key,
  }) async {}
  @override
  Future<BackupSnapshot> decrypt(
    String source,
    String target, {
    String? pin,
    Uint8List? key,
  }) async {
    if (invalid) throw const BackupProblem(BackupFailure.invalidPackage);
    return BackupSnapshot(
      directory: target,
      files: ['hajnal.sqlite'],
      summary: summary(key == null),
    );
  }
}

class Files implements BackupFiles {
  int free = 1 << 40;
  @override
  Future<String> privateRoot() async => '/private';
  @override
  Future<int> availableBytes() async => free;
  @override
  Future<String?> pickBackup() async => '/private/import.hajnalbak';
  @override
  Future<bool> saveBackup(String path) async => true;
  @override
  Future<void> syncPath(String path, {bool directory = false}) async {}
}

class Keys implements BackupKeyStore {
  bool missing = false;
  @override
  Future<Uint8List> rollbackKey() async => Uint8List(32);
  @override
  Future<Uint8List?> existingRollbackKey() async =>
      missing ? null : Uint8List(32);
  @override
  Future<void> clear() async {}
}

class Runtime implements BackupRuntime {
  int closed = 0, opened = 0, failOpens = 0;
  @override
  Future<void> quiesce() async {
    closed++;
  }

  @override
  Future<void> reopen() async {
    opened++;
    if (failOpens > 0) {
      failOpens--;
      throw StateError('open');
    }
  }
}

void main() {
  late Workspace work;
  late Snapshots data;
  late Archive archive;
  late Files files;
  late Keys keys;
  late Runtime runtime;
  late BackupService service;
  setUp(() {
    work = Workspace();
    data = Snapshots();
    archive = Archive();
    files = Files();
    keys = Keys();
    runtime = Runtime();
    service = BackupService(
      archive: archive,
      snapshots: data,
      files: files,
      keys: keys,
      workspace: work,
      runtime: runtime,
    );
  });
  test(
    'inspect is read-only, cancel does not replace, confirm preserves target lock',
    () async {
      await service.pickImport();
      await service.inspect('001234');
      expect(data.writes, isEmpty);
      expect(runtime.closed, 0);
      await service.cancel();
      expect(data.writes, isEmpty);
      await service.pickImport();
      await service.inspect('001234');
      final stagedJob = work.journal!.job;
      await service.restore();
      expect(data.writes, ['lock', '$stagedJob/staged']);
      expect(runtime.opened, 1);
      expect(work.journal, isNull);
    },
  );
  test('bad PIN and low space never close writers or replace', () async {
    await service.pickImport();
    archive.invalid = true;
    await expectLater(service.inspect('001234'), throwsA(isA<BackupProblem>()));
    expect(data.writes, isEmpty);
    expect(runtime.closed, 0);
    archive.invalid = false;
    files.free = 0;
    await service.pickImport();
    await expectLater(service.inspect('001234'), throwsA(isA<BackupProblem>()));
    expect(runtime.closed, 0);
  });
  test(
    'replace error restores old encrypted generation before reopen',
    () async {
      await service.pickImport();
      await service.inspect('001234');
      data.failNew = true;
      await expectLater(service.restore(), throwsA(isA<BackupProblem>()));
      expect(data.writes.last, endsWith('/recovered'));
      expect(runtime.opened, 1);
      expect(work.journal, isNull);
    },
  );
  for (final phase in [
    'staged',
    'rollback-verified',
    'prepared',
    'files-replaced',
    'reopened-valid',
  ]) {
    test('startup recovery at $phase opens no mixed generation', () async {
      work.journal = RestoreJournal('a' * 32, phase);
      await service.recover();
      expect(
        data.writes.length,
        phase == 'prepared' || phase == 'files-replaced' ? 1 : 0,
      );
      if (phase == 'staged') {
        expect(work.journal, isNull);
      } else {
        expect(work.journal, isNotNull);
        await service.completeRecovery();
        expect(work.journal, isNull);
      }
      expect(runtime.opened, 0);
    });
  }
  test(
    'startup open failure restores old generation and keeps evidence for full reopen',
    () async {
      work.journal = RestoreJournal('a' * 32, 'reopened-valid');
      await service.recover();
      expect(data.writes, isEmpty);
      await service.recoverAfterOpenFailure();
      expect(data.writes.single, endsWith('/recovered'));
      expect(work.journal?.phase, 'recovered');
      expect(work.deleted, isNot(contains('a' * 32)));
      await service.completeRecovery();
      expect(work.journal, isNull);
    },
  );
  test('missing device key fails closed and keeps recovery evidence', () async {
    keys.missing = true;
    work.journal = RestoreJournal('a' * 32, 'prepared');
    await expectLater(service.recover(), throwsA(isA<BackupProblem>()));
    expect(work.journal, isNotNull);
    expect(work.deleted, isEmpty);
    expect(data.writes, isEmpty);
  });
  test('failed old reopen retains durable recovery evidence', () async {
    await service.pickImport();
    await service.inspect('001234');
    runtime.failOpens = 2;
    await expectLater(service.restore(), throwsA(isA<BackupProblem>()));
    expect(work.journal?.phase, 'recovered');
    expect(work.deleted, isNot(contains('0' * 32)));
    await service.resumeRecovery();
    expect(work.journal, isNull);
  });
  test('export cleanup runs even when services fail to reopen', () async {
    runtime.failOpens = 1;
    await expectLater(service.export('001234'), throwsA(isA<BackupProblem>()));
    expect(work.deleted, contains('0' * 32));
    expect(work.journal, isNull);
  });
}
