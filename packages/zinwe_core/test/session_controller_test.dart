import 'dart:async';
import 'dart:io';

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

  test('L84 (5) follow-up: a token clear that hangs does not hold the '
      'sign-out past 3 s', () async {
    final tokens = _HangingClearTokenStore('zm_1');
    final container = makeContainer(tokens: tokens, serverSignOut: () async {});
    await container.read(sessionControllerProvider.future);

    final watch = Stopwatch()..start();
    await container.read(sessionControllerProvider.notifier).signOut();
    watch.stop();

    expect(tokens.clears, 1, reason: 'the clear was tried');
    expect(watch.elapsed, greaterThanOrEqualTo(cleanupMarkTimeout));
    expect(watch.elapsed, lessThan(cleanupMarkTimeout * 2));
    expect(
      container.read(sessionControllerProvider).value,
      const SessionSignedOut(),
    );
  });

  test('sign-out wipes waiting uploads, opened files and picker copies '
      'even when the upload queue was never made in this run', () async {
    final tmp = await Directory.systemTemp.createTemp('zinwe_wipe_');
    addTearDown(() => tmp.delete(recursive: true));
    final cache = Directory('${tmp.path}/cache')..createSync();
    String at(String name) => '${cache.path}${Platform.pathSeparator}$name';
    Directory(at('uploads')).createSync();
    File(at('uploads/j1-site.jpg')).writeAsStringSync('x');
    Directory(at('opened')).createSync();
    File(at('opened/f-plan.pdf')).writeAsStringSync('x');
    File(at('picked-1700000000-notes.txt')).writeAsStringSync('x');
    Directory(at('file_picker/0b5f')).createSync(recursive: true);
    File(at('file_picker/0b5f/a.pdf')).writeAsStringSync('x');
    File(at('3f2504e0-4f89-41d3-9a0c-0305e82c3301123456789.jpg'))
        .writeAsStringSync('camera');
    File(at('keep.bin')).writeAsStringSync('not ours to delete');

    final kv = MemoryKeyValueStore();
    final key = driveUploadsKey(testEnvironment.kind);
    kv.values[key] = '[{"id":"j1","session_url":"https://x"}]';
    final container = makeContainer(
      tokens: MemoryTokenStore('zm_1'),
      store: kv,
      serverSignOut: () async {},
      overrides: [fileCacheDirProvider.overrideWithValue(() async => cache)],
    );
    await container.read(sessionControllerProvider.future);
    await container.read(sessionControllerProvider.notifier).signOut();

    expect(kv.values.containsKey(key), isFalse);
    // The files go in the background.
    for (var i = 0; i < 100 && cache.listSync().length > 1; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    final left = cache.listSync().map(
      (e) => e.uri.pathSegments.where((p) => p.isNotEmpty).last,
    );
    expect(left, ['keep.bin']);
  });
}

/// A Keystore whose token clear never finishes (a hung platform channel).
final class _HangingClearTokenStore implements TokenStore {
  _HangingClearTokenStore(this._token);

  String? _token;
  int clears = 0;

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> write(String token) async => _token = token;

  @override
  Future<void> clear() {
    clears += 1;
    return Completer<void>().future;
  }
}
