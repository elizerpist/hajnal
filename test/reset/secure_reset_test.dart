import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/app_lock/data/secure_lock_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('reset removes current and orphaned Hajnal PINs only', () async {
    const first = 'lock-aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
    const orphan = 'lock-bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
    const other = 'lock-not-a-hajnal-pin';
    FlutterSecureStorage.setMockInitialValues({
      first: 'pin',
      orphan: 'old',
      other: 'keep',
      'other-key': 'keep',
    });
    const store = SecureLockStore();
    await store.clearHajnalPins();
    await store.clearHajnalPins();
    expect(await store.read(first), isNull);
    expect(await store.read(orphan), isNull);
    expect(await store.read(other), 'keep');
    expect(await store.read('other-key'), 'keep');
  });
}
