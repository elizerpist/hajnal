import '../../../core/database/history_scroll_fixture.dart'
    show HistoryScrollFixture;
import 'dart:io';
import 'package:path/path.dart' as p;
import '../application/backup_ports.dart';

const backupDatabaseName = 'hajnal.sqlite';
const backupFixtureMarker = HistoryScrollFixture.markerName;
const backupOwnedDirectories = ['voice', 'voice_staging', 'artwork'];
const backupOwnedFiles = [
  backupDatabaseName,
  'hajnal.sqlite-wal',
  'hajnal.sqlite-shm',
  'hajnal.sqlite-journal',
  backupFixtureMarker,
];
final _memoFile = RegExp(r'^[0-9a-f]{32}\.m4a$');
final _artworkFile = RegExp(r'^artwork-[0-9]+-[0-9]+\.img$');

bool isBackupFilePath(String path, {required bool portable}) {
  if (path.length > 256 ||
      path.contains('\\') ||
      path.contains('\n') ||
      path.contains('\r') ||
      path.contains('\u0000')) {
    return false;
  }
  if (path == backupDatabaseName) return true;
  if (!portable && path == backupFixtureMarker) return true;
  final parts = path.split('/');
  if (parts.length != 2) return false;
  if (parts[0] == 'voice' || (!portable && parts[0] == 'voice_staging')) {
    return _matches(_memoFile, parts[1]);
  }
  if (parts[0] != 'artwork') return false;
  return _matches(_artworkFile, parts[1]) ||
      (!portable &&
          parts[1].endsWith('.tmp') &&
          _matches(_artworkFile, parts[1].substring(0, parts[1].length - 4)));
}

/// The same strict inventory is used for staging, snapshot and replacement.
Future<List<String>> backupInventory(
  Directory root, {
  required bool portable,
}) async {
  if (await FileSystemEntity.type(root.path, followLinks: false) !=
      FileSystemEntityType.directory) {
    throw const BackupProblem(BackupFailure.invalidPackage);
  }
  final files = <String>[];
  await for (final entity in root.list(recursive: true, followLinks: false)) {
    final relative = p
        .relative(entity.path, from: root.path)
        .split(p.separator)
        .join('/');
    final type = await FileSystemEntity.type(entity.path, followLinks: false);
    if (type == FileSystemEntityType.directory &&
        (relative == 'voice' ||
            relative == 'artwork' ||
            (!portable && relative == 'voice_staging'))) {
      continue;
    }
    if (type != FileSystemEntityType.file ||
        !isBackupFilePath(relative, portable: portable)) {
      throw const BackupProblem(BackupFailure.invalidPackage);
    }
    files.add(relative);
  }
  if (!files.contains(backupDatabaseName)) {
    throw const BackupProblem(BackupFailure.invalidPackage);
  }
  files.sort();
  return files;
}

Future<void> backupReadable(File file, {int? exact, int? maximum}) async {
  if (await FileSystemEntity.type(file.path, followLinks: false) !=
      FileSystemEntityType.file) {
    throw const BackupProblem(BackupFailure.invalidPackage);
  }
  final handle = await file.open();
  try {
    final length = await handle.length();
    if (length <= 0 ||
        (exact != null && length != exact) ||
        (maximum != null && length > maximum)) {
      throw const BackupProblem(BackupFailure.invalidPackage);
    }
    // Stream the entire file: a successful stat does not prove its bytes readable.
    var read = 0;
    while (read < length) {
      final chunk = await handle.read((length - read).clamp(0, 65536).toInt());
      if (chunk.isEmpty) {
        throw const BackupProblem(BackupFailure.invalidPackage);
      }
      read += chunk.length;
    }
  } finally {
    await handle.close();
  }
}

Future<void> backupCopy(File source, File target) async {
  await target.parent.create(recursive: true);
  final input = await source.open();
  final output = await target.open(mode: FileMode.write);
  try {
    while (true) {
      final bytes = await input.read(65536);
      if (bytes.isEmpty) break;
      await output.writeFrom(bytes);
    }
    await output.flush();
  } finally {
    await input.close();
    await output.close();
  }
}

bool _matches(RegExp pattern, String value) =>
    pattern.firstMatch(value)?.group(0) == value;

Future<Set<String>> backupOwnedInventory(Directory root) async {
  final result = <String>{backupDatabaseName};
  for (final name in [...backupOwnedDirectories, backupFixtureMarker]) {
    final path = p.join(root.path, name);
    final type = await FileSystemEntity.type(path, followLinks: false);
    if (type == FileSystemEntityType.notFound) continue;
    if (name == backupFixtureMarker) {
      if (type != FileSystemEntityType.file) {
        throw const BackupProblem(BackupFailure.storage);
      }
      result.add(name);
      continue;
    }
    if (type != FileSystemEntityType.directory) {
      throw const BackupProblem(BackupFailure.storage);
    }
    await for (final entity in Directory(path).list(followLinks: false)) {
      final relative = '$name/${p.basename(entity.path)}';
      if (await FileSystemEntity.type(entity.path, followLinks: false) !=
              FileSystemEntityType.file ||
          !isBackupFilePath(relative, portable: false)) {
        throw const BackupProblem(BackupFailure.storage);
      }
      result.add(relative);
    }
  }
  return result;
}
