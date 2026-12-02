import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../application/lock_store.dart';

class SecureLockStore implements SecretStore {
  const SecureLockStore();
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      resetOnError: false,
      migrateOnAlgorithmChange: false,
    ),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  Future<void> clearHajnalPins() async {
    final keys = await _storage.readAll();
    final pinKey = RegExp(r'^lock-[a-f0-9]{32}$');
    for (final key in keys.keys.where(pinKey.hasMatch).toList()) {
      await _storage.delete(key: key);
    }
  }

  @override
  Future<String?> read(String key) => _storage.read(key: key);
  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);
  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}
