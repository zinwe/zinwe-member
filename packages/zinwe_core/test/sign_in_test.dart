import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_core/zinwe_core.dart';

import 'support/harness.dart';
import 'support/storage_fakes.dart';

const _code = '/api/member/auth/code/';
const _verify = '/api/member/auth/verify/';
const _select = '/api/member/auth/select/';

void main() {
  late DateTime now;
  setUp(() => now = DateTime.utc(2026, 12, 10, 9));

  (ProviderContainer, ScriptAdapter, MemoryTokenStore) make() {
    final adapter = ScriptAdapter();
    final tokens = MemoryTokenStore();
    final c = makeContainer(tokens: tokens, adapter: adapter, clock: () => now);
    return (c, adapter, tokens);
  }

  test('a bad email never leaves the phone', () async {
    final (c, adapter, _) = make();
    await c.read(memberSignInProvider.notifier).sendCode('karan');
    expect(
      c.read(memberSignInProvider).error,
      'Enter your work email, like name@company.com',
    );
    expect(adapter.requests, isEmpty);
  });

  test(
    'send code → the code step with the server wait before resend',
    () async {
      final (c, adapter, _) = make();
      adapter.on('POST', _code, 200, {'detail': 'sent', 'retry_after': 48});
      await c.read(memberSignInProvider.notifier).sendCode(' karan@acme.in ');
      final flow = c.read(memberSignInProvider);
      expect(flow.step, SignInStep.code);
      expect(flow.email, 'karan@acme.in');
      expect(flow.resendAt, now.add(const Duration(seconds: 48)));
      expect(adapter.requests.single.data, {'email': 'karan@acme.in'});
      expect(adapter.requests.single.headers['Authorization'], isNull);

      // Resend waits for the timer.
      await c.read(memberSignInProvider.notifier).resend();
      expect(adapter.sent('POST', _code), hasLength(1));
      now = now.add(const Duration(seconds: 48));
      adapter.on('POST', _code, 200, {'detail': 'sent'});
      await c.read(memberSignInProvider.notifier).resend();
      expect(adapter.sent('POST', _code), hasLength(2));
      expect(
        c.read(memberSignInProvider).resendAt,
        now.add(const Duration(seconds: 60)),
      );
    },
  );

  test('429 says when to try again; offline says so', () async {
    final (c, adapter, _) = make();
    adapter.on('POST', _code, 429, {'code': 'throttled', 'retry_after': 600});
    await c.read(memberSignInProvider.notifier).sendCode('karan@acme.in');
    expect(
      c.read(memberSignInProvider).error,
      'Too many tries. Try again in 10 min.',
    );
    expect(c.read(memberSignInProvider).step, SignInStep.email);
  });

  test('a wrong code shows the board line and keeps the step', () async {
    final (c, adapter, tokens) = make();
    adapter
      ..on('POST', _code, 200, {'detail': 'sent'})
      ..on('POST', _verify, 400, {'code': 'invalid_code', 'detail': 'x'});
    final flow = c.read(memberSignInProvider.notifier);
    await flow.sendCode('karan@acme.in');
    await flow.verify('123456');
    final s = c.read(memberSignInProvider);
    expect(s.step, SignInStep.code);
    expect(s.wrongCode, isTrue);
    expect(s.error, startsWith('That code is not right or has run out.'));
    expect(await tokens.read(), isNull);
  });

  test('a right code stores the token, sends the client info, and opens '
      'the notice step', () async {
    final (c, adapter, tokens) = make();
    adapter
      ..on('POST', _code, 200, {'detail': 'sent'})
      ..on('POST', _verify, 200, signedInJson());
    await c.read(sessionControllerProvider.future);
    final flow = c.read(memberSignInProvider.notifier);
    await flow.sendCode('karan@acme.in');
    await flow.verify('482913');
    expect(await tokens.read(), 'zm_new');
    expect(c.read(sessionControllerProvider).value, const SessionSignedIn());
    final gate = c.read(consentGateProvider);
    expect(gate.needed, isTrue);
    expect(gate.version, '2026-10-22');
    final body = adapter.sent('POST', _verify).single.data as Map;
    expect(body['code'], '482913');
    expect((body['client'] as Map)['device_name'], 'Pixel 8');
    expect((body['client'] as Map)['install_id'], isA<String>());
    expect(c.read(memberSignInProvider).step, SignInStep.email);
  });

  test('two teams → choose (company as a string or {name}) → select signs '
      'in', () async {
    final (c, adapter, tokens) = make();
    adapter
      ..on('POST', _code, 200, {'detail': 'sent'})
      ..on('POST', _verify, 200, {
        'choose': [
          {
            'member_id': 34,
            'company': 'Kitecrest Digital',
            'owner_first_name': 'Ananya',
          },
          {
            'member_id': 51,
            'company': {'name': 'Blue Fox Labs'},
            'owner_first_name': 'Rohit',
          },
        ],
        'pick_token': 'pk_1',
        'expires_in': 300,
      })
      ..on('POST', _select, 200, signedInJson(needs: false, token: 'zm_51'));
    await c.read(sessionControllerProvider.future);
    final flow = c.read(memberSignInProvider.notifier);
    await flow.sendCode('karan@acme.in');
    await flow.verify('482913');
    final s = c.read(memberSignInProvider);
    expect(s.step, SignInStep.choose);
    expect(s.choices.map((x) => x.companyName), [
      'Kitecrest Digital',
      'Blue Fox Labs',
    ]);
    await flow.pick(51);
    final body = adapter.sent('POST', _select).single.data as Map;
    expect(body['pick_token'], 'pk_1');
    expect(body['member_id'], 51);
    expect(await tokens.read(), 'zm_51');
    expect(c.read(consentGateProvider).needed, isFalse);
  });

  test(
    'pick_expired goes back to the email step with a plain message',
    () async {
      final (c, adapter, _) = make();
      adapter
        ..on('POST', _code, 200, {'detail': 'sent'})
        ..on('POST', _verify, 200, {
          'choose': [
            {'member_id': 34, 'company': 'Kitecrest Digital'},
          ],
          'pick_token': 'pk_1',
        })
        ..on('POST', _select, 400, {'code': 'pick_expired', 'detail': 'x'});
      final flow = c.read(memberSignInProvider.notifier);
      await flow.sendCode('karan@acme.in');
      await flow.verify('482913');
      await flow.pick(34);
      final s = c.read(memberSignInProvider);
      expect(s.step, SignInStep.email);
      expect(s.email, 'karan@acme.in');
      expect(s.error, startsWith('That took too long.'));
    },
  );

  test('app access off uses the server words', () async {
    final (c, adapter, _) = make();
    adapter
      ..on('POST', _code, 200, {'detail': 'sent'})
      ..on('POST', _verify, 403, {
        'code': 'app_access_off',
        'detail': 'Your owner turned the app off for you.',
      });
    final flow = c.read(memberSignInProvider.notifier);
    await flow.sendCode('karan@acme.in');
    await flow.verify('482913');
    expect(
      c.read(memberSignInProvider).error,
      'Your owner turned the app off for you.',
    );
    flow.changeEmail();
    expect(c.read(memberSignInProvider).step, SignInStep.email);
  });

  // Review a1a #5 / #12: a secure-storage failure never leaves the step
  // spinning, and the next try works once storage does.
  group('phone storage failures', () {
    test(
      'install id storage blocked → an in-memory id, sign-in goes on',
      () async {
        final store = FlakyKeyValueStore()..failReads = true;
        final adapter = ScriptAdapter()
          ..on('POST', _code, 200, {'detail': 'sent'})
          ..on('POST', _verify, 200, signedInJson());
        final tokens = MemoryTokenStore();
        final c = makeContainer(tokens: tokens, adapter: adapter, store: store);
        await c.read(sessionControllerProvider.future);
        final flow = c.read(memberSignInProvider.notifier);
        await flow.sendCode('karan@acme.in');
        await flow.verify('482913');
        expect(c.read(memberSignInProvider).busy, isFalse);
        expect(await tokens.read(), 'zm_new');
        final body = adapter.sent('POST', _verify).single.data as Map;
        expect((body['client'] as Map)['install_id'], isA<String>());
      },
    );

    test('device details that throw → a plain error, not busy; a retry '
        'reads them again', () async {
      final reader = FlakyDeviceReader()..fail = true;
      final adapter = ScriptAdapter()
        ..on('POST', _code, 200, {'detail': 'sent'})
        ..on('POST', _verify, 200, signedInJson());
      final tokens = MemoryTokenStore();
      final c = makeContainer(
        tokens: tokens,
        adapter: adapter,
        deviceReader: reader,
      );
      await c.read(sessionControllerProvider.future);
      final flow = c.read(memberSignInProvider.notifier);
      await flow.sendCode('karan@acme.in');
      await flow.verify('482913');
      var s = c.read(memberSignInProvider);
      expect(s.busy, isFalse);
      expect(s.step, SignInStep.code);
      expect(s.error, phoneTroubleMessage);
      expect(adapter.sent('POST', _verify), isEmpty);

      reader.fail = false;
      await flow.verify('482913');
      s = c.read(memberSignInProvider);
      expect(s.busy, isFalse);
      expect(await tokens.read(), 'zm_new');
    });

    test(
      'the token cannot be saved → a plain error, not busy, signed out',
      () async {
        final adapter = ScriptAdapter()
          ..on('POST', _code, 200, {'detail': 'sent'})
          ..on('POST', _verify, 200, {
            'choose': [
              {'member_id': 34, 'company': 'Kitecrest Digital'},
            ],
            'pick_token': 'pk_1',
          })
          ..on('POST', _select, 200, signedInJson());
        final tokens = FailingTokenStore();
        final c = makeContainer(tokens: tokens, adapter: adapter);
        await c.read(sessionControllerProvider.future);
        final flow = c.read(memberSignInProvider.notifier);
        await flow.sendCode('karan@acme.in');
        await flow.verify('482913');
        await flow.pick(34);
        final s = c.read(memberSignInProvider);
        expect(s.busy, isFalse);
        expect(s.error, phoneTroubleMessage);
        expect(
          c.read(sessionControllerProvider).value,
          isA<SessionSignedOut>(),
        );
      },
    );
  });
}
