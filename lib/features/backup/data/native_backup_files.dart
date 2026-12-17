import 'package:flutter/services.dart';

import '../application/backup_ports.dart';

/// Owns the system picker boundary; archive creation and recovery own file content.
class ChannelBackupFiles implements BackupFiles {
  static const _channel = MethodChannel('hu.elizerpist.hajnal/backup');

  Future<T?> _invoke<T>(String method, [Map<String, Object>? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on PlatformException catch (error) {
      throw BackupProblem(switch (error.code) {
        'space' => BackupFailure.insufficientSpace,
        'busy' => BackupFailure.busy,
        _ => BackupFailure.storage,
      });
    } on MissingPluginException {
      throw const BackupProblem(BackupFailure.storage);
    } on TypeError {
      throw const BackupProblem(BackupFailure.storage);
    }
  }

  @override
  Future<String> privateRoot() async {
    final path = await _invoke<String>('privateRoot');
    if (path == null || !path.startsWith('/')) {
      throw const BackupProblem(BackupFailure.storage);
    }
    return path;
  }

  @override
  Future<int> availableBytes() async {
    final bytes = await _invoke<int>('availableBytes');
    if (bytes == null || bytes < 0) {
      throw const BackupProblem(BackupFailure.storage);
    }
    return bytes;
  }

  @override
  Future<String?> pickBackup() async {
    final path = await _invoke<String>('pickBackup');
    if (path != null && !path.startsWith('/')) {
      throw const BackupProblem(BackupFailure.storage);
    }
    return path;
  }

  @override
  Future<bool> saveBackup(String completeEncryptedPath) async {
    final saved = await _invoke<bool>('saveBackup', {
      'path': completeEncryptedPath,
    });
    if (saved == null) throw const BackupProblem(BackupFailure.storage);
    return saved;
  }

  @override
  Future<void> syncPath(String path, {bool directory = false}) async {
    await _invoke<void>('syncPath', {'path': path, 'directory': directory});
  }
}
