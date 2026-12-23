import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_core/zinwe_core.dart';

import '../support/harness.dart';

/// A Keystore whose writes never finish (a hung platform channel).
final class HangingKeyValueStore implements KeyValueStore {
  final Map<String, String> values = {};
  int writes = 0;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) {
    writes += 1;
    return Completer<void>().future;
  }

  @override
  Future<void> delete(String key) async => values.remove(key);
}

void main() {
  const marker = 'zinwe.zinwe.push_cleanup';
  const token = 'zinwe.zinwe.cleanup_token';

  group('L84 (3): the kept sign-out token is dropped after 7 days', () {
    test('the day it was kept is recorded; the server part is still due '
        'just under 7 days later', () async {
      var now = DateTime.utc(2026, 12, 1, 9);
      final kv = MemoryKeyValueStore();
      final cleanup = PushCleanup(kv, AppKind.member, now: () => now);
      await cleanup.mark(token: 'zm_old');
      final saved = jsonDecode(kv.values[marker]!) as Map;
      expect(saved['token_at'], now.millisecondsSinceEpoch);

      now = now.add(const Duration(days: 7) - const Duration(minutes: 1));
      final held = await cleanup.pending();
      expect(held?.server, isTrue);
      expect(held?.token, 'zm_old');
    });

    test('at 7 days the token is deleted even though the retry never went '
        'through; the FCM part stays', () async {
      var now = DateTime.utc(2026, 12, 1, 9);
      final kv = MemoryKeyValueStore();
      final cleanup = PushCleanup(kv, AppKind.member, now: () => now);
      await cleanup.mark(token: 'zm_old');

      now = now.add(PushCleanup.tokenKeep);
      final held = await cleanup.pending();
      expect(held, isNotNull);
      expect(held!.server, isFalse);
      expect(held.token, isNull);
      expect(held.fcm, isTrue);
      expect(kv.values.containsKey(token), isFalse);
      final saved = jsonDecode(kv.values[marker]!) as Map;
      expect(saved['server'], isFalse);
      expect(saved.containsKey('token_at'), isFalse);
    });

    test('an old token with nothing else to do leaves no marker', () async {
      var now = DateTime.utc(2026, 12, 1, 9);
      final kv = MemoryKeyValueStore();
      final cleanup = PushCleanup(kv, AppKind.member, now: () => now);
      await cleanup.mark(token: 'zm_old');
      await cleanup.save(server: true, fcm: false);

      now = now.add(const Duration(days: 8));
      expect(await cleanup.pending(), isNull);
      expect(kv.values, isEmpty);
    });

    test('a second failed sign-out keeps the first day', () async {
      var now = DateTime.utc(2026, 12, 1, 9);
      final first = now.millisecondsSinceEpoch;
      final kv = MemoryKeyValueStore();
      final cleanup = PushCleanup(kv, AppKind.member, now: () => now);
      await cleanup.mark(token: 'zm_old');
      now = now.add(const Duration(days: 3));
      await cleanup.mark(token: 'zm_newer');
      await cleanup.save(server: true, fcm: true);
      expect((jsonDecode(kv.values[marker]!) as Map)['token_at'], first);

      now = DateTime.utc(2026, 12, 8, 9);
      expect((await cleanup.pending())!.server, isFalse);
    });

    test('a marker from before L84 (no day) starts its 7 days now', () async {
      var now = DateTime.utc(2026, 12, 20);
      final kv = MemoryKeyValueStore({
        marker: '{"server":true,"fcm":true}',
        token: 'zm_old',
      });
      final cleanup = PushCleanup(kv, AppKind.member, now: () => now);
      expect((await cleanup.pending())!.server, isTrue);
      expect(
        (jsonDecode(kv.values[marker]!) as Map)['token_at'],
        now.millisecondsSinceEpoch,
      );
      now = now.add(const Duration(days: 7));
      expect((await cleanup.pending())!.server, isFalse);
      expect(kv.values.containsKey(token), isFalse);
    });
  });

  test('L84 (5): a clean-up marker write that hangs does not hold the '
      'sign-out past 3 s', () async {
    final tokens = MemoryTokenStore('zm_1');
    final kv = HangingKeyValueStore();
    final container = makeContainer(
      tokens: tokens,
      store: kv,
      serverSignOut: () async {},
    );
    await container.read(sessionControllerProvider.future);

    final watch = Stopwatch()..start();
    await container.read(sessionControllerProvider.notifier).signOut();
    watch.stop();

    expect(kv.writes, greaterThan(0), reason: 'the marker write was tried');
    expect(watch.elapsed, lessThan(cleanupMarkTimeout * 2));
    expect(watch.elapsed, greaterThanOrEqualTo(cleanupMarkTimeout));
    expect(await tokens.read(), isNull);
    expect(
      container.read(sessionControllerProvider).value,
      const SessionSignedOut(),
    );
  });
}
