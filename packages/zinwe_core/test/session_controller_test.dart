import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_core/zinwe_core.dart';

import 'support/harness.dart';

void main() {
  test('no stored token means signed out', () async {
    final container = makeContainer(tokens: MemoryTokenStore());
    expect(
      await container.read(sessionControllerProvider.future),
      const SessionSignedOut(),
    );
  });

  test('a stored token means signed in', () async {
    final container = makeContainer(tokens: MemoryTokenStore('zm_1'));
    expect(
      await container.read(sessionControllerProvider.future),
      const SessionSignedIn(),
    );
  });

  test('signIn stores the token', () async {
    final tokens = MemoryTokenStore();
    final container = makeContainer(tokens: tokens);
    await container.read(sessionControllerProvider.future);

    await container.read(sessionControllerProvider.notifier).signIn('zm_new');

    expect(await tokens.read(), 'zm_new');
    expect(
      container.read(sessionControllerProvider).value,
      const SessionSignedIn(),
    );
  });

  test('signOut tells the server, then clears the phone', () async {
    final tokens = MemoryTokenStore('zm_1');
    var serverCalls = 0;
    final container = makeContainer(
      tokens: tokens,
      serverSignOut: () async => serverCalls++,
    );
    await container.read(sessionControllerProvider.future);

    await container.read(sessionControllerProvider.notifier).signOut();

    expect(serverCalls, 1);
    expect(await tokens.read(), isNull);
    expect(
      container.read(sessionControllerProvider).value,
      const SessionSignedOut(),
    );
  });

  test('signOut still clears the phone when offline', () async {
    final tokens = MemoryTokenStore('zm_1');
    final container = makeContainer(
      tokens: tokens,
      serverSignOut: () async =>
          throw const NetworkError(NetworkFailure.offline),
    );
    await container.read(sessionControllerProvider.future);

    await container.read(sessionControllerProvider.notifier).signOut();

    expect(await tokens.read(), isNull);
    expect(
      container.read(sessionControllerProvider).value,
      const SessionSignedOut(),
    );
  });

  test('a 401 on a signed-in call ends the session with its reason', () async {
    final tokens = MemoryTokenStore('zm_1');
    final container = makeContainer(
      tokens: tokens,
      adapter: StubAdapter(401, {
        'code': 'app_access_off',
        'detail': 'Your access to the app is off.',
      }),
    );
    await container.read(sessionControllerProvider.future);

    await expectLater(
      container.read(memberSessionsApiProvider).me(),
      throwsA(isA<UnauthorizedError>()),
    );
    await pumpEventQueue();

    expect(await tokens.read(), isNull);
    expect(
      container.read(sessionControllerProvider).value,
      const SessionSignedOut(
        reason: 'app_access_off',
        detail: 'Your access to the app is off.',
      ),
    );
    // The sign-in screen's line: the server's own words win.
    expect(
      (container.read(sessionControllerProvider).value! as SessionSignedOut)
          .message,
      'Your access to the app is off.',
    );
  });

  test('the member app signs out with the member logout call', () async {
    final adapter = StubAdapter(204);
    final container = makeContainer(
      tokens: MemoryTokenStore('zm_1'),
      adapter: adapter,
    );
    await container.read(sessionControllerProvider.future);

    await container.read(sessionControllerProvider.notifier).signOut();

    expect(adapter.requests.single.path, '/api/member/auth/logout/');
    expect(adapter.requests.single.headers['Authorization'], 'Member zm_1');
  });
}
