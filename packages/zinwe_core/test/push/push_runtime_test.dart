// MB6: push inside the app (specs/v20.md §3, core §5.1): channels, the
// token registered while signed in (members once the notice is accepted,
// never while an update is required), rotated tokens sent again, the token
// forgotten on sign-out, a push in front wakes the live channel, a tap
// opens its screen.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_core/testing.dart';
import 'package:zinwe_core/zinwe_core.dart';

import '../support/harness.dart';

Map<String, Object?> meJson({bool needs = false}) => {
  'member': {'id': 34, 'name': 'Karan', 'email': 'k@acme.in', 'role': 'x'},
  'company': {'id': 12, 'name': 'Kitecrest Digital'},
  'session': {'id': 's-1', 'current': true},
  'consent': {
    'current_version': '2026-12-01',
    'needs_acceptance': needs,
    'notice_url': '/legal/member-notice',
  },
};

const registered = {
  'id': 7,
  'settings': {'enabled': true},
};

final businessEnv = AppEnvironment.resolve(
  kind: AppKind.business,
  flavorName: 'dev',
  appVersion: '2.0.0',
  buildNumber: '1',
);

void main() {
  late FakePushMessaging fcm;
  late FakeNotifyBridge bridge;

  setUp(() {
    fcm = FakePushMessaging();
    bridge = FakeNotifyBridge();
  });

  Future<(ProviderContainer, ScriptAdapter)> boot({
    String? token = 'zm_1',
    ScriptAdapter? adapter,
    AppEnvironment? environment,
    MemoryKeyValueStore? store,
  }) async {
    final a = adapter ?? ScriptAdapter();
    final c = makeContainer(
      tokens: MemoryTokenStore(token),
      adapter: a,
      environment: environment,
      store: store,
      overrides: [
        pushMessagingProvider.overrideWithValue(fcm),
        notifyBridgeProvider.overrideWithValue(bridge),
        notifyDispatcherHandleProvider.overrideWithValue(42),
      ],
    );
    c.listen(pushRuntimeProvider, (_, _) {});
    if (environment?.kind != AppKind.business) {
      c.listen(consentGateProvider, (_, _) {});
    }
    await c.read(sessionControllerProvider.future);
    await pumpEventQueue();
    await c.read(pushRuntimeProvider.notifier).settled;
    await pumpEventQueue();
    await c.read(pushRuntimeProvider.notifier).settled;
    return (c, a);
  }

  List<String> calls(ScriptAdapter a) => [
    for (final r in a.requests)
      if (r.path.startsWith('/api/push/')) '${r.method} ${r.path}',
  ];

  test('member, notice accepted: channels, the dispatcher handle, then PUT '
      'with app, install id, token and version', () async {
    final adapter = ScriptAdapter()
      ..on('GET', '/api/member/me/', 200, meJson())
      ..on('PUT', '/api/push/device/', 200, registered);
    final (c, _) = await boot(adapter: adapter);
    expect(bridge.channels.map((ch) => ch.id), [
      'chat',
      'task',
      'approval',
      'alert',
      'quiet',
    ]);
    expect((bridge.handle, bridge.app), (42, AppKind.member));
    expect(calls(adapter), ['PUT /api/push/device/']);
    final body = adapter.sent('PUT', '/api/push/device/').single.data as Map;
    expect(body['app'], 'zinwe');
    expect(body['fcm_token'], 'fcm-1');
    expect(body['app_version'], '0.1.0');
    expect(body['install_id'], isNotEmpty);
    expect(fcm.permissionAsks, 1);
    expect(c.read(pushRuntimeProvider), PushStatus.registered);
  });

  test('member, notice not accepted: no PUT (consent-gated)', () async {
    final adapter = ScriptAdapter()
      ..on('GET', '/api/member/me/', 200, meJson(needs: true));
    await boot(adapter: adapter);
    expect(calls(adapter), isEmpty);
  });

  test('an update required: no PUT', () async {
    final adapter = ScriptAdapter()
      ..on('GET', '/api/member/me/', 200, meJson())
      ..on('GET', '/api/app/version/', 200, {
        'update': 'required',
        'min_version': '9.0.0',
      });
    final c = makeContainer(
      tokens: MemoryTokenStore('zm_1'),
      adapter: adapter,
      overrides: [
        pushMessagingProvider.overrideWithValue(fcm),
        notifyBridgeProvider.overrideWithValue(bridge),
        notifyDispatcherHandleProvider.overrideWithValue(42),
      ],
    );
    c
      ..listen(consentGateProvider, (_, _) {})
      ..listen(versionGateProvider, (_, _) {});
    await c.read(versionGateProvider.notifier).check();
    c.listen(pushRuntimeProvider, (_, _) {});
    await c.read(sessionControllerProvider.future);
    await pumpEventQueue();
    await c.read(pushRuntimeProvider.notifier).settled;
    expect(calls(adapter), isEmpty);
  });

  test('a rotated token is sent again; the same token is not', () async {
    final adapter = ScriptAdapter()
      ..on('GET', '/api/member/me/', 200, meJson())
      ..on('PUT', '/api/push/device/', 200, registered)
      ..on('PUT', '/api/push/device/', 200, registered);
    final (c, _) = await boot(adapter: adapter);
    await c.read(pushRuntimeProvider.notifier).resumed();
    await c.read(pushRuntimeProvider.notifier).settled;
    expect(calls(adapter), hasLength(1), reason: 'same token: no repeat');
    fcm.rotate('fcm-2');
    await pumpEventQueue();
    await c.read(pushRuntimeProvider.notifier).settled;
    expect(calls(adapter), hasLength(2));
    expect(
      (adapter.sent('PUT', '/api/push/device/').last.data as Map)['fcm_token'],
      'fcm-2',
    );
  });

  test('a failed PUT is tried again on resume', () async {
    final adapter = ScriptAdapter()
      ..on('GET', '/api/member/me/', 200, meJson())
      ..on('PUT', '/api/push/device/', 502);
    final (c, _) = await boot(adapter: adapter);
    expect(c.read(pushRuntimeProvider), isNot(PushStatus.registered));
    adapter.on('PUT', '/api/push/device/', 200, registered);
    await c.read(pushRuntimeProvider.notifier).resumed();
    await c.read(pushRuntimeProvider.notifier).settled;
    expect(c.read(pushRuntimeProvider), PushStatus.registered);
  });

  test(
    'settings.enabled false (no Firebase on the server) → serverOff',
    () async {
      final adapter = ScriptAdapter()
        ..on('GET', '/api/member/me/', 200, meJson())
        ..on('PUT', '/api/push/device/', 200, {
          'id': 7,
          'settings': {'enabled': false},
        });
      final (c, _) = await boot(adapter: adapter);
      expect(c.read(pushRuntimeProvider), PushStatus.serverOff);
    },
  );

  test('no Firebase on this build: unavailable, nothing registered', () async {
    fcm.available = false;
    final adapter = ScriptAdapter()
      ..on('GET', '/api/member/me/', 200, meJson());
    final (c, _) = await boot(adapter: adapter);
    expect(c.read(pushRuntimeProvider), PushStatus.unavailable);
    expect(calls(adapter), isEmpty);
    expect(bridge.channels, isNotEmpty, reason: 'channels still exist');
  });

  test('Business sign-out: DELETE this install only (never auth/logout), '
      'then the FCM token is forgotten', () async {
    final adapter = ScriptAdapter()
      ..on('PUT', '/api/push/device/', 200, registered)
      ..on('DELETE', '/api/push/device/', 204);
    final (c, _) = await boot(
      token: 'ot_1',
      adapter: adapter,
      environment: businessEnv,
    );
    expect((bridge.handle, bridge.app), (42, AppKind.business));
    final put = adapter.sent('PUT', '/api/push/device/').single.data as Map;
    expect(put['app'], 'zinwe_business');
    await c.read(sessionControllerProvider.notifier).signOut();
    await pumpEventQueue();
    await c.read(pushRuntimeProvider.notifier).settled;
    expect(calls(adapter), [
      'PUT /api/push/device/',
      'DELETE /api/push/device/',
    ]);
    final del = adapter.sent('DELETE', '/api/push/device/').single.data as Map;
    expect(del, {'app': 'zinwe_business', 'install_id': put['install_id']});
    expect(adapter.requests.where((r) => r.path.contains('logout')), isEmpty);
    expect(fcm.deletes, 1);
    expect(c.read(pushRuntimeProvider), PushStatus.idle);
  });

  test('a push in front with a cursor wakes the live channel (the cursor is '
      'never stored); a data-only owner ask is drawn even in front', () async {
    final adapter = ScriptAdapter()
      ..on('PUT', '/api/push/device/', 200, registered);
    var wakes = 0;
    final c = makeContainer(
      tokens: MemoryTokenStore('ot_1'),
      adapter: adapter,
      environment: businessEnv,
      overrides: [
        pushMessagingProvider.overrideWithValue(fcm),
        notifyBridgeProvider.overrideWithValue(bridge),
        notifyDispatcherHandleProvider.overrideWithValue(42),
        liveRuntimeProvider.overrideWith(() => _SpyLive(() => wakes++)),
      ],
    );
    c.listen(pushRuntimeProvider, (_, _) {});
    await c.read(sessionControllerProvider.future);
    await pumpEventQueue();
    await c.read(pushRuntimeProvider.notifier).settled;
    fcm
      ..arrive(PushData.parse({'kind': 'chat', 'link': '/chat/g/1'})!)
      ..arrive(
        PushData.parse({
          'v': '1',
          'kind': 'approval',
          'id': 'approval-981',
          'channel': 'approval',
          'title': 'Karan wants to take a break',
          'link': '/activity?member=34',
          'cursor': '10241',
          'approval':
              '{"type":"break","id":981,"actions":["approve","decline"]}',
        })!,
      );
    await pumpEventQueue();
    expect(wakes, 1, reason: 'only the push with a cursor');
    expect(bridge.shown.single.tag, 'approval-981');
    expect(c.read(liveCursorHolderProvider).value, isNull);
  });

  test('a tap (system-drawn, app-drawn or the launch push) opens its '
      'screen', () async {
    fcm.initialPush = PushData.parse({'kind': 'task', 'link': '/tasks/812'});
    final adapter = ScriptAdapter()
      ..on('GET', '/api/member/me/', 200, meJson())
      ..on('PUT', '/api/push/device/', 200, registered);
    final (c, _) = await boot(adapter: adapter);
    final open = c.read(pushOpenProvider.notifier);
    expect(open.take(), const TaskTarget(812));
    expect(open.take(), isNull, reason: 'once');

    fcm.tap(PushData.parse({'kind': 'chat', 'link': '/chat/g/12'})!);
    await pumpEventQueue();
    expect(open.take(), const ChatThreadTarget(12));

    bridge.launch = (link: 'https://evil.example/x', kind: 'chat');
    await c.read(pushRuntimeProvider.notifier).resumed();
    expect(open.take(), const HomeTarget());
  });
}

final class _SpyLive extends LiveRuntime {
  _SpyLive(this.onWake);

  final void Function() onWake;

  @override
  LiveStatus build() => const LiveStatus(
    phase: LivePhase.idle,
    transport: LiveTransport.ws,
    stretchPolls: false,
  );

  @override
  void wake() => onWake();
}
