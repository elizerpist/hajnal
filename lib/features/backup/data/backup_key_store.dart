import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import '../../app_lock/application/lock_store.dart';
import '../application/backup_ports.dart';

class DeviceBackupKeyStore implements BackupKeyStore {
  DeviceBackupKeyStore(this.store);
  final SecretStore store;
  static const keyName = 'hajnal-backup-rollback-v1';
  @override
  Future<Uint8List?> existingRollbackKey() async {
    final value = await store.read(keyName);
    if (value == null) return null;
    try {
      final key = base64Decode(value);
      if (key.length != 32) {
        key.fillRange(0, key.length, 0);
        throw const FormatException();
      }
      return key;
    } catch (_) {
      throw const BackupProblem(BackupFailure.interrupted);
    }
  }

  @override
  Future<Uint8List> rollbackKey() async {
    final existing = await existingRollbackKey();
    if (existing != null) return existing;
    final random = Random.secure();
    final key = Uint8List.fromList(
      List.generate(32, (_) => random.nextInt(256)),
    );
    try {
      await store.write(keyName, base64Encode(key));
      final readBack = await existingRollbackKey();
      try {
        var difference = 0;
        if (readBack == null) throw const BackupProblem(BackupFailure.storage);
        for (var i = 0; i < 32; i++) {
          difference |= key[i] ^ readBack[i];
        }
        if (difference != 0) throw const BackupProblem(BackupFailure.storage);
      } finally {
        if (readBack != null) readBack.fillRange(0, readBack.length, 0);
      }
      return key;
    } catch (_) {
      key.fillRange(0, key.length, 0);
      rethrow;
    }
  }

  @override
  Future<void> clear() => store.delete(keyName);
}
