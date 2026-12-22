// MB5a / L75(1): the store inside the app: opens on sign-in, takes over the
// MB4 cursor once, wipes on sign-out and on a cold start signed out; a
// network change wakes the live channel at once (core §3.10).
import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_core/testing.dart';
import 'package:zinwe_core/zinwe_core.dart';

import '../support/harness.dart';

Future<(ProviderContainer, FakeLiveServer)> boot({
  String? token = 'zm_1',
  MemoryKeyValueStore? store,
  StoreKeeper? keeper,
  Stream<List<ConnectivityResult>>? network,
  ScriptAdapter? adapter,
  List<Override> overrides = const [],
}) async {
  final server = FakeLiveServer();
  final c = makeContainer(
    tokens: MemoryTokenStore(token),
    adapter: adapter ?? ScriptAdapter(),
    overrides: overrides,
    liveDeps: server.deps(),
    store: store,
    storeKeeper: keeper,
    network: network,
  );
  c.listen(liveRuntimeProvider, (_, _) {});
  await c.read(sessionControllerProvider.future);
  await pumpEventQueue();
  await settle();
  return (c, server);
}

void main() {
  test('signed in → the store opens before the first ticket and the MB4 '
      'cursor moves into it once: the channel resumes from it', () async {
    final kv = MemoryKeyValueStore({
      'zinwe.zinwe.live.cursor': '{"subject":"m34","cursor":"10230"}',
    });
    final (c, server) = await boot(store: kv);
    expect(server.ticketCalls, 1);
    expect(server.last!.sent.first['cursor'], '10230');
    expect(kv.values.containsKey('zinwe.zinwe.live.cursor'), isFalse);
    final session = c.read(storeRuntimeProvider)!;
    expect(c.read(localStoreProvider), same(session.store));
    expect(c.read(outboxProvider), same(session.outbox));
    await session.engine.idle;
    expect((await session.store.readCursor())!.subject, 'm34');
  });

  test('the cursor follows live events into the store', () async {
    final (c, server) = await boot();
    server.emit('task.upsert', {
      'task_id': 5,
      'rev': 2,
      'task': {'id': 5, 'rev': 2, 'title': 'Call Lumen', 'status': 'sent'},
    });
    await settle();
    final session = (await c.read(storeRuntimeProvider.notifier).ready())!;
    await session.engine.idle;
    expect((await session.store.task(5))!.title, 'Call Lumen');
    expect(
      (await session.store.readCursor())!.cursor,
      c.read(liveCursorHolderProvider).value!.cursor,
    );
  });

  test('a cold start signed out wipes what an earlier run left', () async {
    final dir = Directory.systemTemp.createTempSync('zinwe_rt_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final leftover = File('${dir.path}/zinwe_store_0123456789abcdef.db')
      ..writeAsStringSync('old');
    File('${dir.path}/zinwe_store_0123456789abcdef.db-wal')
        .writeAsStringSync('old');
    final kv = MemoryKeyValueStore({
      'zinwe.zinwe.store':
          '{"file":"zinwe_store_0123456789abcdef.db","key":"${'a' * 64}"}',
      'zinwe.zinwe.live.cursor': '{"subject":"m34","cursor":"9"}',
    });
    final keeper = StoreKeeper(
      secure: kv,
      recordKey: 'zinwe.zinwe.store',
      directory: () async => dir,
      opener: (_, _) => NativeDatabase.memory(),
    );
    final (c, server) = await boot(token: null, store: kv, keeper: keeper);
    await c.read(storeRuntimeProvider.notifier).ready();
    expect(server.ticketCalls, 0);
    expect(leftover.existsSync(), isFalse);
    expect(dir.listSync(), isEmpty);
    expect(kv.values, isEmpty);
  });

  test('a session ended by the server (401 code) wipes the store', () async {
    final kv = MemoryKeyValueStore();
    final (c, _) = await boot(store: kv);
    expect(kv.values.containsKey('zinwe.zinwe.store'), isTrue);
    await c
        .read(sessionControllerProvider.notifier)
        .serverEnded('session_revoked');
    await settle();
    expect(await c.read(storeRuntimeProvider.notifier).ready(), isNull);
    expect(kv.values.containsKey('zinwe.zinwe.store'), isFalse);
  });

  test('sign out, then a new sign-in → a new, empty store (account '
      'switch)', () async {
    final kv = MemoryKeyValueStore();
    final (c, _) = await boot(store: kv);
    final first = (await c.read(storeRuntimeProvider.notifier).ready())!;
    await first.store.putTask({'id': 1, 'rev': 1, 'title': 'Theirs'});
    final firstRecord = kv.values['zinwe.zinwe.store'];
    await c.read(sessionControllerProvider.notifier).signOut();
    await settle();
    await c.read(sessionControllerProvider.notifier).signIn('zm_2');
    await settle();
    final second = (await c.read(storeRuntimeProvider.notifier).ready())!;
    expect(second, isNot(same(first)));
    expect(await second.store.tasks(), isEmpty);
    expect(kv.values['zinwe.zinwe.store'], isNot(firstRecord));
  });

  group('network changes (L75 1)', () {
    late StreamController<List<ConnectivityResult>> net;
    setUp(() => net = StreamController.broadcast());
    tearDown(() => net.close());

    test('a change with a way out reconnects at once; the first report, '
        'going offline and a repeat do not', () async {
      final (c, server) = await boot(network: net.stream);
      expect(server.ticketCalls, 1);
      net.add([ConnectivityResult.wifi]); // how things stand at start
      await settle();
      expect(server.ticketCalls, 1);
      net.add([ConnectivityResult.mobile]); // wifi → mobile
      await settle();
      expect(server.ticketCalls, 2);
      expect(server.sockets.first.closed, isTrue);
      expect(c.read(liveRuntimeProvider).phase, LivePhase.synced);
      net.add([ConnectivityResult.mobile]);
      await settle();
      net.add([ConnectivityResult.none]);
      await settle();
      expect(server.ticketCalls, 2);
      net.add([ConnectivityResult.wifi]); // back online
      await settle();
      expect(server.ticketCalls, 3);
    });

    test('signed out, a network change takes no ticket', () async {
      final (_, server) = await boot(token: null, network: net.stream);
      net
        ..add([ConnectivityResult.wifi])
        ..add([ConnectivityResult.mobile]);
      await settle();
      expect(server.ticketCalls, 0);
    });
  });

  group('a1b review', () {
    final logged = <String>[];
    setUp(() {
      logged.clear();
      StoreRuntime.log = logged.add;
    });
    tearDown(() => StoreRuntime.log = debugPrint);

    /// Answers a full load: open task 1, done task 2, no chats.
    ScriptAdapter loads({int times = 1}) {
      final a = ScriptAdapter();
      for (var i = 0; i < times; i++) {
        a
          ..on('GET', '/api/tasks/', 200, {
            'results': [
              {'id': 1, 'rev': 1, 'title': 'Old one', 'status': 'sent'},
            ],
            'next_cursor': null,
            'server_time': '2026-12-22T06:00:00Z',
          })
          ..on('GET', '/api/tasks/', 200, {
            'results': [
              {'id': 2, 'rev': 1, 'title': 'Done one', 'status': 'done'},
            ],
            'next_cursor': null,
            'server_time': '2026-12-22T06:00:00Z',
          })
          ..on('GET', '/api/member/chat/', 200, <Object?>[])
          ..on('GET', '/api/member/admin-chat/', 200, <Object?>[]);
      }
      return a;
    }

    test('#12: an upgrade moves the MB4 cursor (the channel resumes, never '
        'says fresh) and still fills the new store over REST', () async {
      final kv = MemoryKeyValueStore({
        'zinwe.zinwe.live.cursor': '{"subject":"m34","cursor":"10230"}',
      });
      final adapter = loads();
      final (c, server) = await boot(store: kv, adapter: adapter);
      expect(server.last!.sent.first['cursor'], '10230');
      final session = (await c.read(storeRuntimeProvider.notifier).ready())!;
      await session.engine.idle;
      await settle();
      expect([for (final t in await session.store.tasks()) t.id]..sort(), [
        1,
        2,
      ]);
      expect(await session.store.kvGet(StoreKeys.reloadPending), isNull);
    });

    test('#1 #13: live switched off for the company → the store walks '
        'changed_since over REST', () async {
      final adapter = loads();
      final (c, server) = await boot(adapter: adapter);
      final session = (await c.read(storeRuntimeProvider.notifier).ready())!;
      await session.engine.idle;
      await settle();
      expect(await session.store.tasks(), isNotEmpty);
      int walks() => adapter
          .sent('GET', '/api/tasks/')
          .where((r) => r.queryParameters['changed_since'] != null)
          .length;
      // The channel's first `fresh` came while start()'s full load ran: one
      // walk after it instead of a second load (L78(3)).
      final before = walks();
      expect(before, lessThanOrEqualTo(1));

      server.enabled = false;
      c.read(liveRuntimeProvider.notifier).wake();
      await settle();
      await session.engine.idle;
      expect(c.read(liveRuntimeProvider).phase, LivePhase.off);
      expect(walks(), greaterThan(before));
    });

    test('#20: a step of the open/wipe chain that throws never stops a '
        'later sign-out from wiping', () async {
      var reads = 0;
      final kv = MemoryKeyValueStore();
      final (c, _) = await boot(
        store: kv,
        overrides: [
          chatSourceProvider.overrideWith((ref) {
            if (reads++ == 0) throw StateError('boom');
            return const NoChatSource();
          }),
        ],
      );
      expect(await c.read(storeRuntimeProvider.notifier).ready(), isNull);
      expect(logged, contains('zinwe store: StateError'));
      expect(kv.values.containsKey('zinwe.zinwe.store'), isTrue);
      await c.read(sessionControllerProvider.notifier).signOut();
      await settle();
      await c.read(storeRuntimeProvider.notifier).ready();
      expect(kv.values.containsKey('zinwe.zinwe.store'), isFalse);
    });

    test('L78(2): a live batch that cannot be written → the channel rewinds '
        'to the stored cursor and replays from there', () async {
      final (c, server) = await boot(adapter: loads(times: 2));
      final session = (await c.read(storeRuntimeProvider.notifier).ready())!;
      await session.engine.idle;
      await settle();
      final stored = (await session.store.readCursor())!.cursor;
      final socketsBefore = server.sockets.length;
      await session.store.db.customStatement(
        'CREATE TRIGGER no_seen BEFORE INSERT ON seen_events '
        "BEGIN SELECT RAISE(ABORT, 'disk said no'); END",
      );
      server.emit('task.upsert', {
        'task_id': 5,
        'rev': 2,
        'task': {'id': 5, 'rev': 2, 'title': 'Call Lumen', 'status': 'sent'},
      });
      await settle();
      await session.engine.idle;
      await settle();
      expect((await session.store.readCursor())!.cursor, stored);
      // One new socket from the stored cursor; the replay fails again but
      // does not rewind again inside 30 s (no reconnect loop).
      expect(server.sockets.length, socketsBefore + 1);
      expect(server.sockets.last.sent.first['cursor'], stored);
    });

    test(
      '#14: what the store logs is a type and a code, never a body',
      () async {
        final (c, _) = await boot();
        final session = (await c.read(storeRuntimeProvider.notifier).ready())!;
        await session.engine.idle;
        await settle();
        expect(logged, isNotEmpty);
        for (final line in logged) {
          expect(line, matches(RegExp(r'^zinwe store: \w+(\([\w ,.-]*\))?$')));
        }
      },
    );
  });
}
