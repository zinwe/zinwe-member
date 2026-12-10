import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_core/zinwe_core.dart';

import 'support/harness.dart';
import 'support/storage_fakes.dart';

void main() {
  test('device names read like the sessions list (L42)', () {
    expect(androidDeviceName('Google', 'Pixel 8'), 'Pixel 8');
    expect(androidDeviceName('samsung', 'SM-S911B'), 'Samsung SM-S911B');
    expect(androidDeviceName('OnePlus', 'OnePlus 12'), 'OnePlus 12');
    expect(androidDeviceName('', ''), 'Android phone');
  });

  test('uuidV4 makes version-4 ids', () {
    final id = uuidV4(Random(1));
    expect(
      RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      ).hasMatch(id),
      isTrue,
      reason: id,
    );
  });

  test('the install id is made once and kept; junk is replaced', () async {
    final store = MemoryKeyValueStore();
    final first = await InstallId(store, key: 'k').get();
    final again = await InstallId(store, key: 'k').get();
    expect(again, first);
    expect(store.writes, 1);
    store.values['k'] = 'not-a-uuid';
    final fresh = await InstallId(store, key: 'k').get();
    expect(fresh, isNot('not-a-uuid'));
  });

  test('client info carries app, device, OS, version and install id', () async {
    final store = MemoryKeyValueStore();
    final container = makeContainer(tokens: MemoryTokenStore(), store: store);
    final info = await container.read(clientInfoProvider.future);
    expect(info.toJson(), {
      'app': 'zinwe',
      'platform': 'android',
      'device_name': 'Pixel 8',
      'os_version': 'Android 15',
      'app_version': '0.1.0',
      'install_id': store.values['zinwe.zinwe.install_id'],
    });
  });

  test(
    'the live cursor store coalesces writes and survives a restart',
    () async {
      final store = MemoryKeyValueStore();
      final cursors = LiveCursorStore(store, key: 'c');
      for (var i = 1; i <= 50; i++) {
        cursors.save('m34', '$i');
      }
      await cursors.flush();
      expect(store.writes, lessThan(5));
      final reopened = LiveCursorStore(store, key: 'c');
      await reopened.load();
      expect(reopened.value, (subject: 'm34', cursor: '50'));
      store.values['c'] = '{broken';
      await reopened.load();
      expect(reopened.value, isNull);
      cursors.save('m34', '51');
      await cursors.clear();
      expect(store.values.containsKey('c'), isFalse);
    },
  );

  // Review a1a #3: a blocked Keystore never fails the install id for good.
  test('install id with storage blocked: one in-memory id this run, and '
      'storage is tried again', () async {
    final store = FlakyKeyValueStore()..failReads = true;
    final id = InstallId(store, key: 'k');
    final a = await id.get();
    final b = await id.get();
    expect(a, b);
    expect(store.reads, 2, reason: 'a failed read is not cached');
    store.failReads = false;
    expect(await id.get(), a, reason: 'the same id is saved once it can be');
    expect(store.values['k'], a);
    expect(await InstallId(store, key: 'k').get(), a);

    final writes = FlakyKeyValueStore()..failWrites = true;
    final w = InstallId(writes, key: 'k');
    final first = await w.get();
    writes.failWrites = false;
    expect(await w.get(), first);
    expect(writes.values['k'], first);
  });
}
