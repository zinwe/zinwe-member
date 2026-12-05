import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_core/zinwe_core.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('SecureTokenStore writes, reads and clears its own key', () async {
    FlutterSecureStorage.setMockInitialValues({'other.key': 'keep'});
    final store = SecureTokenStore(key: 'zinwe.zinwe.token');

    expect(await store.read(), isNull);
    await store.write('zm_abc');
    expect(await store.read(), 'zm_abc');

    // A new instance reads what the first one stored.
    expect(await SecureTokenStore(key: 'zinwe.zinwe.token').read(), 'zm_abc');

    await store.clear();
    expect(await store.read(), isNull);
    expect(await const FlutterSecureStorage().read(key: 'other.key'), 'keep');
  });

  test('MemoryTokenStore behaves the same', () async {
    final store = MemoryTokenStore('zm_1');
    expect(await store.read(), 'zm_1');
    await store.write('zm_2');
    expect(await store.read(), 'zm_2');
    await store.clear();
    expect(await store.read(), isNull);
  });
}
