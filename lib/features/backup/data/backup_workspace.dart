import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:path/path.dart' as p;
import '../application/backup_ports.dart';

/// Owns only the excluded private backup workspace and its durable journal.
class FileBackupWorkspace implements BackupWorkspace {
  FileBackupWorkspace(this.root, this.files);
  final String root;
  final BackupFiles files;
  static final _job = RegExp(r'^[a-f0-9]{32}$');
  static final _import = RegExp(r'^import-[a-f0-9]{32}\.hajnalbak$');
  static const _phases = {
    'staged',
    'rollback-verified',
    'prepared',
    'files-replaced',
    'recovered',
    'reopened-valid',
  };
  String get _journal => p.join(root, 'restore-journal.json');

  @override
  String jobDirectory(String job) {
    if (!_job.hasMatch(job)) throw const BackupProblem(BackupFailure.storage);
    return p.join(root, job);
  }

  @override
  String path(String job, String name) {
    if (!_job.hasMatch(job) ||
        !RegExp(r'^[a-z][a-z.-]*$').hasMatch(name) ||
        name.contains('..')) {
      throw const BackupProblem(BackupFailure.storage);
    }
    return p.join(jobDirectory(job), name);
  }

  @override
  Future<String> createJob() async {
    final rootType = await FileSystemEntity.type(root, followLinks: false);
    if (rootType == FileSystemEntityType.notFound) {
      await Directory(root).create(recursive: true);
    } else if (rootType != FileSystemEntityType.directory) {
      throw const BackupProblem(BackupFailure.storage);
    }
    final random = Random.secure();
    final job = List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    await Directory(p.join(root, job)).create();
    await files.syncPath(root, directory: true);
    return job;
  }

  @override
  Future<RestoreJournal?> readJournal() async {
    final type = await FileSystemEntity.type(_journal, followLinks: false);
    if (type == FileSystemEntityType.notFound) return null;
    if (type != FileSystemEntityType.file ||
        await File(_journal).length() > 1024) {
      throw const BackupProblem(BackupFailure.interrupted);
    }
    try {
      final value =
          jsonDecode(await File(_journal).readAsString())
              as Map<String, dynamic>;
      if (value.length != 3 ||
          value['version'] != 1 ||
          value['job'] is! String ||
          !_job.hasMatch(value['job']) ||
          !_phases.contains(value['phase'])) {
        throw const FormatException();
      }
      final dir = p.join(root, value['job'] as String);
      if (await FileSystemEntity.type(dir, followLinks: false) !=
          FileSystemEntityType.directory) {
        throw const FormatException();
      }
      return RestoreJournal(value['job'], value['phase']);
    } catch (_) {
      throw const BackupProblem(BackupFailure.interrupted);
    }
  }

  @override
  Future<void> writeJournal(RestoreJournal journal) async {
    path(journal.job, 'staged');
    if (!_phases.contains(journal.phase)) {
      throw const BackupProblem(BackupFailure.storage);
    }
    final temp = File('$_journal.tmp');
    if (await FileSystemEntity.type(temp.path, followLinks: false) ==
        FileSystemEntityType.link) {
      throw const BackupProblem(BackupFailure.interrupted);
    }
    await temp.writeAsString(
      jsonEncode({'version': 1, 'job': journal.job, 'phase': journal.phase}),
      flush: true,
    );
    await files.syncPath(temp.path);
    await temp.rename(_journal);
    await files.syncPath(root, directory: true);
  }

  @override
  Future<void> clearJournal() async {
    if (await File(_journal).exists()) await File(_journal).delete();
    await files.syncPath(root, directory: true);
  }

  @override
  Future<void> deleteJob(String job) async {
    path(job, 'staged');
    final dir = p.join(root, job);
    final type = await FileSystemEntity.type(dir, followLinks: false);
    if (type == FileSystemEntityType.directory) {
      await Directory(dir).delete(recursive: true);
    } else if (type != FileSystemEntityType.notFound) {
      throw const BackupProblem(BackupFailure.interrupted);
    }
    await files.syncPath(root, directory: true);
  }

  @override
  Future<void> cleanAbandoned({String? keepJob}) async {
    await for (final entity in Directory(root).list(followLinks: false)) {
      final name = p.basename(entity.path);
      if (_job.hasMatch(name) && name != keepJob) await deleteJob(name);
      if (_import.hasMatch(name)) await deleteImport(entity.path);
      if (name == 'restore-journal.json.tmp') {
        if (entity is! File) {
          throw const BackupProblem(BackupFailure.interrupted);
        }
        await entity.delete();
      }
    }
    await files.syncPath(root, directory: true);
  }

  @override
  Future<int> fileBytes(String path) async {
    if (!p.isWithin(root, path) ||
        await FileSystemEntity.type(path, followLinks: false) !=
            FileSystemEntityType.file) {
      throw const BackupProblem(BackupFailure.invalidPackage);
    }
    return File(path).length();
  }

  @override
  Future<void> erase() async {
    // Reset owns this entire OS-backup-excluded root, including failed recovery evidence.
    await for (final entity in Directory(root).list(followLinks: false)) {
      await entity.delete(recursive: entity is Directory);
    }
    await files.syncPath(root, directory: true);
  }

  @override
  Future<void> deleteImport(String path) async {
    if (p.normalize(p.dirname(path)) != p.normalize(root) ||
        !_import.hasMatch(p.basename(path))) {
      throw const BackupProblem(BackupFailure.storage);
    }
    final type = await FileSystemEntity.type(path, followLinks: false);
    if (type == FileSystemEntityType.file) {
      await File(path).delete();
    } else if (type != FileSystemEntityType.notFound) {
      throw const BackupProblem(BackupFailure.storage);
    }
    await files.syncPath(root, directory: true);
  }
}
