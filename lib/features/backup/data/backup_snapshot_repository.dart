import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';
import '../application/backup_ports.dart';
import 'backup_snapshot_files.dart';
import 'backup_snapshot_worker.dart';

/// The caller closes every writer before snapshot/replacement and owns recovery.
class SqliteBackupSnapshotRepository implements BackupSnapshots {
  SqliteBackupSnapshotRepository(
    this.root, {
    required this.syncPath,
    required this.workspace,
  });
  final Directory root;
  final BackupWorkspace workspace;
  final Future<void> Function(String path, bool directory) syncPath;

  @override
  Future<int> estimateBytes() async {
    var bytes = 0;
    for (final name in [...backupOwnedFiles, ...backupOwnedDirectories]) {
      final path = p.join(root.path, name);
      final type = await FileSystemEntity.type(path, followLinks: false);
      if (type == FileSystemEntityType.link) {
        throw const BackupProblem(BackupFailure.storage);
      }
      if (type == FileSystemEntityType.file) bytes += await File(path).length();
      if (type == FileSystemEntityType.directory) {
        await for (final entity in Directory(
          path,
        ).list(recursive: true, followLinks: false)) {
          final childType = await FileSystemEntity.type(
            entity.path,
            followLinks: false,
          );
          if (childType == FileSystemEntityType.link) {
            throw const BackupProblem(BackupFailure.storage);
          }
          if (childType == FileSystemEntityType.file) {
            bytes += await File(entity.path).length();
          }
        }
      }
    }
    return bytes;
  }

  @override
  Future<BackupSnapshot> snapshot(
    String outputDirectory, {
    required bool portable,
  }) async {
    final output = Directory(outputDirectory);
    _separate(output);
    if (await FileSystemEntity.type(output.path, followLinks: false) !=
        FileSystemEntityType.notFound) {
      throw const BackupProblem(BackupFailure.storage);
    }
    await output.create(recursive: true);
    try {
      final references = await runBackupMaterialization(
        root.path,
        output.path,
        portable,
      );
      final files = portable ? references : await _ownedInventory();
      for (final name in files.where((name) => name != backupDatabaseName)) {
        await backupCopy(
          File(p.join(root.path, name)),
          File(p.join(output.path, name)),
        );
      }
      final summary = await validate(output.path, portable: portable);
      await _syncGeneration(output);
      return BackupSnapshot(
        directory: output.path,
        files: await backupInventory(output, portable: portable),
        summary: summary,
      );
    } catch (error) {
      if (await output.exists()) await output.delete(recursive: true);
      if (error is BackupProblem) rethrow;
      throw const BackupProblem(BackupFailure.storage);
    }
  }

  @override
  Future<void> validateCurrent() async {
    await _validate(root.path, portable: false, current: true);
  }

  @override
  Future<BackupSummary> validate(String directory, {required bool portable}) =>
      _validate(directory, portable: portable);

  Future<BackupSummary> _validate(
    String directory, {
    required bool portable,
    bool current = false,
  }) async {
    final staged = Directory(directory);
    if (!current) _separate(staged);

    String? validationJob;
    try {
      validationJob = await workspace.createJob();
      final canonicalPath = workspace.path(validationJob, 'constraints.sqlite');
      final validated = await runBackupValidation(
        directory,
        canonicalPath,
        portable,
        current,
      );
      if (current) return validated;
      // Only a private stage is normalized; the active generation is read-only.
      final database = File(p.join(staged.path, backupDatabaseName));
      final oldBytes = await database.length();
      await backupCopy(File(canonicalPath), database);
      await syncPath(database.path, false);
      await syncPath(staged.path, true);
      return BackupSummary(
        createdAt: validated.createdAt,
        schemaVersion: validated.schemaVersion,
        counts: validated.counts,
        totalBytes: validated.totalBytes - oldBytes + await database.length(),
        portable: validated.portable,
      );
    } catch (error) {
      if (error is BackupProblem) rethrow;
      throw const BackupProblem(BackupFailure.invalidPackage);
    } finally {
      if (validationJob != null) await workspace.deleteJob(validationJob);
    }
  }

  @override
  Future<void> keepTargetLocalState(String stagedDirectory) async {
    _separate(Directory(stagedDirectory));
    final targetPath = p.join(root.path, backupDatabaseName);
    if (await FileSystemEntity.type(targetPath, followLinks: false) !=
        FileSystemEntityType.file) {
      throw const BackupProblem(BackupFailure.storage);
    }
    final target = sqlite3.open(targetPath, mode: OpenMode.readOnly);
    try {
      final rows = target.select(
        'SELECT id,mode,credential_slot,failed_attempts,retry_deadline,retry_boot FROM lock_settings',
      );
      if (rows.length != 1 || rows.single['id'] != 1) {
        throw const BackupProblem(BackupFailure.storage);
      }
      final stagedPath = p.join(stagedDirectory, backupDatabaseName);
      if (await FileSystemEntity.type(stagedPath, followLinks: false) !=
          FileSystemEntityType.file) {
        throw const BackupProblem(BackupFailure.invalidPackage);
      }
      final staged = sqlite3.open(stagedPath);
      try {
        staged.execute('DELETE FROM lock_settings');
        staged.execute(
          'INSERT INTO lock_settings(id,mode,credential_slot,failed_attempts,retry_deadline,retry_boot) VALUES(?,?,?,?,?,?)',
          rows.single.values.toList(),
        );
      } finally {
        staged.dispose();
      }
      await syncPath(stagedPath, false);
      await syncPath(stagedDirectory, true);
    } finally {
      target.dispose();
    }
    // Keep the device's suppression marker so reopening cannot recreate test content.
    final marker = File(p.join(root.path, backupFixtureMarker));
    final markerType = await FileSystemEntity.type(
      marker.path,
      followLinks: false,
    );
    if (markerType == FileSystemEntityType.file) {
      await backupCopy(
        marker,
        File(p.join(stagedDirectory, backupFixtureMarker)),
      );
      await syncPath(p.join(stagedDirectory, backupFixtureMarker), false);
      await syncPath(stagedDirectory, true);
    } else if (markerType != FileSystemEntityType.notFound) {
      throw const BackupProblem(BackupFailure.storage);
    }
  }

  @override
  Future<void> replace(String sourceDirectory) async {
    final source = Directory(sourceDirectory);
    _separate(source);
    // Also accepts local rollback generations, including their original lock.
    await validate(source.path, portable: false);
    final files = await backupInventory(source, portable: false);
    await root.create(recursive: true);
    for (final name in [...backupOwnedFiles, ...backupOwnedDirectories]) {
      final path = p.join(root.path, name);
      final type = await FileSystemEntity.type(path, followLinks: false);
      if (type == FileSystemEntityType.directory) {
        await Directory(path).delete(recursive: true);
      } else if (type == FileSystemEntityType.link) {
        await Link(path).delete();
      } else if (type == FileSystemEntityType.file) {
        await File(path).delete();
      } else if (type != FileSystemEntityType.notFound) {
        throw const BackupProblem(BackupFailure.storage);
      }
    }
    await syncPath(root.path, true);
    for (final name in files) {
      await backupCopy(
        File(p.join(source.path, name)),
        File(p.join(root.path, name)),
      );
    }
    await _syncGeneration(root);
  }

  Future<void> _syncGeneration(Directory directory) async {
    for (final name
        in directory.path == root.path
            ? await _ownedInventory()
            : await backupInventory(directory, portable: false)) {
      await syncPath(p.join(directory.path, name), false);
    }
    for (final name in backupOwnedDirectories) {
      final path = p.join(directory.path, name);
      if (await Directory(path).exists()) await syncPath(path, true);
    }
    await syncPath(directory.path, true);
    await syncPath(directory.parent.path, true);
  }

  Future<Set<String>> _ownedInventory() => backupOwnedInventory(root);

  void _separate(Directory directory) {
    final active = p.normalize(p.absolute(root.path));
    final staged = p.normalize(p.absolute(directory.path));
    if (active == staged || p.isWithin(staged, active)) {
      throw const BackupProblem(BackupFailure.storage);
    }
    // Private work may be inside the platform root, but never inside owned media.
    for (final name in backupOwnedDirectories) {
      final media = p.join(active, name);
      if (staged == media || p.isWithin(media, staged)) {
        throw const BackupProblem(BackupFailure.storage);
      }
    }
  }
}
