// MB4: the live channel inside the app: runs while signed in, the notice
// accepted and the version allowed; stops on pause; turns its signals into
// app state.
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_core/testing.dart';
import 'package:zinwe_core/zinwe_core.dart';

import '../support/harness.dart';

Future<(ProviderContainer, FakeLiveServer, MemoryTokenStore)> boot({
  String? token = 'zm_1',
  HttpClientAdapter? adapter,
  MemoryKeyValueStore? store,
}) async {
  final server = FakeLiveServer();
  final tokens = MemoryTokenStore(token);
  final c = makeContainer(
    tokens: tokens,
    adapter: adapter ?? ScriptAdapter(),
    liveDeps: server.deps(),
    store: store,
  );
  c.listen(liveRuntimeProvider, (_, _) {});
  await c.read(sessionControllerProvider.future);
  // The opening notice check answers before the channel starts.
  await pumpEventQueue();
  await settle();
  return (c, server, tokens);
}

void main() {
  test('signed in → the channel runs and screens hear events; the cursor '
      'is the one this phone saved', () async {
    final (c, server, _) = await boot();
    expect(server.ticketCalls, 1);
    expect(c.read(liveRuntimeProvider).phase, LivePhase.synced);
    final heard = <LiveNote>[];
    final sub = c.read(liveRuntimeProvider.notifier).notes.listen(heard.add);
    addTearDown(sub.cancel);
    server.emit('chat.message.new', {'conversation_id': 3});
    await settle();
    expect(heard.whereType<EventNote>().single.event.id, '10241');
  });

  test('signed out → nothing runs', () async {
    final (c, server, _) = await boot(token: null);
    expect(server.ticketCalls, 0);
    expect(c.read(liveRuntimeProvider).phase, LivePhase.idle);
  });

  test('pause stops the socket; resume replays what was missed from the '
      'stored cursor', () async {
    final store = MemoryKeyValueStore();
    final (c, server, _) = await boot(store: store);
    final runtime = c.read(liveRuntimeProvider.notifier);
    final heard = <LiveNote>[];
    final sub = runtime.notes.listen(heard.add);
    addTearDown(sub.cancel);
    runtime.paused();
    await settle();
    expect(server.sockets.single.closed, isTrue);
    expect(c.read(liveRuntimeProvider).phase, LivePhase.idle);
    server.emit('task.upsert', {'task_id': 1, 'rev': 2});
    runtime.resumed();
    await settle();
    expect(server.ticketCalls, 2);
    expect(server.last!.sent.first['cursor'], '10240');
    final ev = heard.whereType<EventNote>().single;
    expect((ev.event.id, ev.replay), ('10241', true));
    // The cursor is in the encrypted store, not in secure storage.
    final session = await c.read(storeRuntimeProvider.notifier).ready();
    await session!.engine.idle;
    expect((await session.store.readCursor())?.cursor, '10241');
    expect(store.values.containsKey('zinwe.zinwe.live.cursor'), isFalse);
  });

  test('ticket 403 consent_required → the notice step, the channel stops; '
      'accepting starts it again', () async {
    final adapter = ScriptAdapter()
      ..on('GET', '/api/member/me/', 200, {
        'member': {'id': 34, 'name': 'K', 'email': 'k@a.in', 'role': 'x'},
        'company': {'id': 12, 'name': 'Acme'},
        'session': {'id': 's', 'current': true},
        'consent': {'current_version': '2026-10-22', 'needs_acceptance': false},
      })
      ..on('GET', '/api/member/me/', 200, {
        'member': {'id': 34, 'name': 'K', 'email': 'k@a.in', 'role': 'x'},
        'company': {'id': 12, 'name': 'Acme'},
        'session': {'id': 's', 'current': true},
        'consent': {'current_version': '2026-10-22', 'needs_acceptance': true},
      })
      ..on('POST', '/api/member/consent/', 200, {
        'consent': {'current_version': '2026-10-22', 'needs_acceptance': false},
      });
    final server = FakeLiveServer()
      ..ticketQueue.add(const HttpFail(403, {'code': 'consent_required'}));
    final c = makeContainer(
      tokens: MemoryTokenStore('zm_1'),
      adapter: adapter,
      liveDeps: server.deps(),
    );
    c
      ..listen(liveRuntimeProvider, (_, _) {})
      ..listen(consentGateProvider, (_, _) {});
    await c.read(sessionControllerProvider.future);
    await pumpEventQueue();
    await settle();
    await settle();
    expect(c.read(consentGateProvider).needed, isTrue);
    expect(c.read(liveRuntimeProvider).phase, LivePhase.idle);
    expect(server.ticketCalls, 1);
    expect(await c.read(consentGateProvider.notifier).accept(), isTrue);
    await settle();
    expect(server.ticketCalls, 2);
    expect(c.read(liveRuntimeProvider).phase, LivePhase.synced);
  });

  test('a ticket refused with a session code signs this phone out', () async {
    final server = FakeLiveServer()
      ..ticketQueue.add(const HttpFail(403, {'code': 'app_access_off'}));
    final tokens = MemoryTokenStore('zm_1');
    final c = makeContainer(
      tokens: tokens,
      adapter: ScriptAdapter(),
      liveDeps: server.deps(),
    );
    c.listen(liveRuntimeProvider, (_, _) {});
    await c.read(sessionControllerProvider.future);
    await pumpEventQueue();
    await settle();
    await settle();
    expect(
      c.read(sessionControllerProvider).value,
      const SessionSignedOut(reason: 'app_access_off'),
    );
    expect(await tokens.read(), isNull);
  });

  test('close 4426 → the update screen gate, the channel stays off', () async {
    final (c, server, _) = await boot();
    c.listen(versionGateProvider, (_, _) {});
    server.closeAll(4426, 'update_required');
    await settle();
    await settle();
    expect(c.read(versionGateProvider).required, isTrue);
    c.read(liveRuntimeProvider.notifier).resumed();
    await settle();
    expect(server.ticketCalls, 1);
  });

  test(
    'signing out stops the channel and wipes the store with its cursor',
    () async {
      final store = MemoryKeyValueStore();
      final (c, server, _) = await boot(store: store);
      final session = await c.read(storeRuntimeProvider.notifier).ready();
      await session!.engine.idle;
      expect(await session.store.readCursor(), isNotNull);
      expect(store.values.containsKey('zinwe.zinwe.store'), isTrue);
      await c.read(sessionControllerProvider.notifier).signOut();
      await settle();
      expect(server.sockets.single.closed, isTrue);
      expect(c.read(liveRuntimeProvider).phase, LivePhase.idle);
      expect(await c.read(storeRuntimeProvider.notifier).ready(), isNull);
      expect(c.read(storeRuntimeProvider), isNull);
      expect(c.read(liveCursorHolderProvider).value, isNull);
      expect(store.values.containsKey('zinwe.zinwe.store'), isFalse);
    },
  );

  // Review a1a #3: pause + resume inside a 429 hold sends no ticket.
  test(
    'ticket 429 retry_after 30, pause, resume → no ticket before 30 s',
    () async {
      final server = FakeLiveServer()
        ..ticketQueue.add(const HttpFail(429, {'retry_after': 30}));
      final c = makeContainer(
        tokens: MemoryTokenStore('zm_1'),
        adapter: ScriptAdapter(),
        liveDeps: server.deps(),
      );
      c.listen(liveRuntimeProvider, (_, _) {});
      await c.read(sessionControllerProvider.future);
      await pumpEventQueue();
      await settle();
      expect(server.ticketCalls, 1);
      expect(c.read(liveRuntimeProvider).phase, LivePhase.waiting);
      final runtime = c.read(liveRuntimeProvider.notifier);
      server.clock.advance(5000);
      runtime.paused();
      await settle();
      expect(c.read(liveRuntimeProvider).phase, LivePhase.idle);
      server.clock.advance(5000);
      runtime.resumed();
      await settle();
      expect(server.ticketCalls, 1, reason: 'still inside the 30 s hold');
      server.clock.advance(19000);
      await settle();
      expect(server.ticketCalls, 1);
      server.clock.advance(2000);
      await settle();
      await settle();
      expect(server.ticketCalls, 2);
      expect(c.read(liveRuntimeProvider).phase, LivePhase.synced);
    },
  );

  test('signing out forgets a hold: the next sign-in asks at once', () async {
    final server = FakeLiveServer()
      ..ticketQueue.add(const HttpFail(429, {'retry_after': 30}));
    final tokens = MemoryTokenStore('zm_1');
    final c = makeContainer(
      tokens: tokens,
      adapter: ScriptAdapter(),
      liveDeps: server.deps(),
    );
    c.listen(liveRuntimeProvider, (_, _) {});
    await c.read(sessionControllerProvider.future);
    await pumpEventQueue();
    await settle();
    await settle();
    expect(server.ticketCalls, 1);
    await c.read(sessionControllerProvider.notifier).signOut();
    await settle();
    c
        .read(consentGateProvider.notifier)
        .fromSignIn(const Consent(needsAcceptance: false));
    await c.read(sessionControllerProvider.notifier).signIn('zm_2');
    await settle();
    await settle();
    expect(server.ticketCalls, 2);
  });

  // Review a1a #9: on a cold start the channel waits for the notice check.
  test(
    'cold start: no ticket until the opening notice check answers',
    () async {
      final server = FakeLiveServer();
      final c = makeContainer(
        tokens: MemoryTokenStore('zm_1'),
        adapter: HangingAdapter(),
        liveDeps: server.deps(),
        consentWait: const Duration(milliseconds: 30),
      );
      c.listen(liveRuntimeProvider, (_, _) {});
      await c.read(sessionControllerProvider.future);
      await settle();
      await settle();
      expect(server.ticketCalls, 0);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      await settle();
      await settle();
      expect(server.ticketCalls, 1);
    },
  );
}
