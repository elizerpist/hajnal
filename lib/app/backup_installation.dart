import 'package:path_provider/path_provider.dart';
import '../features/app_lock/data/secure_lock_store.dart';
import '../features/backup/application/backup_ports.dart';
import '../features/backup/application/backup_service.dart';
import '../features/backup/data/backup_archive.dart';
import '../features/backup/data/backup_snapshot_repository.dart';
import '../features/backup/data/backup_workspace.dart';
import '../features/backup/data/backup_key_store.dart';
import '../features/backup/data/native_backup_files.dart';

/// Composition root; presentation never constructs persistence or platform adapters.
class BackupInstallation {
  static Future<BackupService> create(BackupRuntime runtime) async {
    final files = ChannelBackupFiles();
    final workspace = FileBackupWorkspace(await files.privateRoot(), files);
    return BackupService(
      archive: SodiumBackupArchive(),
      snapshots: SqliteBackupSnapshotRepository(
        await getApplicationSupportDirectory(),
        workspace: workspace,
        syncPath: (path, directory) =>
            files.syncPath(path, directory: directory),
      ),
      files: files,
      keys: DeviceBackupKeyStore(const SecureLockStore()),
      workspace: workspace,
      runtime: runtime,
    );
  }

  static Future<void> eraseForReset() async {
    final files = ChannelBackupFiles();
    await FileBackupWorkspace(await files.privateRoot(), files).erase();
    await DeviceBackupKeyStore(const SecureLockStore()).clear();
  }
}

class CallbackBackupRuntime implements BackupRuntime {
  CallbackBackupRuntime({required this.close, required this.open});
  final Future<void> Function() close, open;
  @override
  Future<void> quiesce() => close();
  @override
  Future<void> reopen() => open();
}

class RecoveryOnlyRuntime implements BackupRuntime {
  @override
  Future<void> quiesce() async =>
      throw StateError('Recovery has no live runtime');
  @override
  Future<void> reopen() async =>
      throw StateError('Recovery has no live runtime');
}
