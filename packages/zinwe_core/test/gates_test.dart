import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_core/zinwe_core.dart';

import 'support/harness.dart';

Map<String, Object?> meJson({required bool needs, String? version}) => {
  'member': {'id': 34, 'name': 'Karan', 'email': 'k@acme.in', 'role': 'x'},
  'company': {'id': 12, 'name': 'Kitecrest Digital'},
  'session': {'id': 's-1', 'current': true},
  'consent': {
    'current_version': version,
    'needs_acceptance': needs,
    'notice_url': '/legal/member-notice',
  },
};

void main() {
  group('consent gate', () {
    test('opened signed in: me says the notice changed → needed', () async {
      final adapter = ScriptAdapter()
        ..on(
          'GET',
          '/api/member/me/',
          200,
          meJson(needs: true, version: '2027-01-05'),
        );
      final c = makeContainer(
        tokens: MemoryTokenStore('zm_1'),
        adapter: adapter,
      );
      c.listen(consentGateProvider, (_, _) {});
      await c.read(sessionControllerProvider.future);
      await pumpEventQueue();
      expect(c.read(consentGateProvider).needed, isTrue);
      expect(c.read(consentGateProvider).version, '2027-01-05');
    });

    test('a 403 consent_required on any call turns the gate on; I agree '
        'sends the version and turns it off', () async {
      final adapter = ScriptAdapter()
        ..on('GET', '/api/member/me/', 200, meJson(needs: false))
        ..on('GET', '/api/member/chat/', 403, {'code': 'consent_required'})
        ..on('GET', '/api/member/me/', 200, meJson(needs: true))
        ..on('POST', '/api/member/consent/', 200, {
          'consent': {
            'version': '2026-10-22',
            'current_version': '2026-10-22',
            'needs_acceptance': false,
          },
        });
      final c = makeContainer(
        tokens: MemoryTokenStore('zm_1'),
        adapter: adapter,
      );
      c.listen(consentGateProvider, (_, _) {});
      await c.read(sessionControllerProvider.future);
      await pumpEventQueue();
      expect(c.read(consentGateProvider).needed, isFalse);
      await expectLater(
        c.read(memberChatApiProvider).conversations(),
        throwsA(isA<ConsentRequiredError>()),
      );
      await pumpEventQueue();
      expect(c.read(consentGateProvider).needed, isTrue);
      // No current_version from the server: the L49 version is sent.
      expect(await c.read(consentGateProvider.notifier).accept(), isTrue);
      expect(adapter.sent('POST', '/api/member/consent/').single.data, {
        'version': memberNoticeVersion,
      });
      expect(memberNoticeVersion, '2026-10-22');
      expect(c.read(consentGateProvider).needed, isFalse);
    });

    test('a version error shows the server words and reads the new '
        'version', () async {
      final adapter = ScriptAdapter()
        ..on(
          'GET',
          '/api/member/me/',
          200,
          meJson(needs: true, version: '2026-10-22'),
        )
        ..on('POST', '/api/member/consent/', 400, {
          'version': ['Accept the current member notice (2027-01-05).'],
        })
        ..on(
          'GET',
          '/api/member/me/',
          200,
          meJson(needs: true, version: '2027-01-05'),
        );
      final c = makeContainer(
        tokens: MemoryTokenStore('zm_1'),
        adapter: adapter,
      );
      c.listen(consentGateProvider, (_, _) {});
      await c.read(sessionControllerProvider.future);
      await pumpEventQueue();
      expect(await c.read(consentGateProvider.notifier).accept(), isFalse);
      final gate = c.read(consentGateProvider);
      expect(gate.error, contains('2027-01-05'));
      expect(gate.needed, isTrue);
      expect(gate.version, '2027-01-05');
    });

    // Review a1a #10: the notice changes mid-session. Sign-in / the opening
    // check stored version A; the server now wants B. The 403 reads `me`
    // again, so the first "I agree" sends B.
    test(
      'a notice that changes mid-session is accepted on the first tap',
      () async {
        final adapter = ScriptAdapter()
          ..on(
            'GET',
            '/api/member/me/',
            200,
            meJson(needs: false, version: '2026-10-22'),
          )
          ..on('GET', '/api/member/chat/', 403, {'code': 'consent_required'})
          ..on('GET', '/api/member/chat/', 403, {'code': 'consent_required'})
          ..on(
            'GET',
            '/api/member/me/',
            200,
            meJson(needs: true, version: '2027-01-05'),
          )
          ..on('POST', '/api/member/consent/', 200, {
            'consent': {
              'version': '2027-01-05',
              'current_version': '2027-01-05',
              'needs_acceptance': false,
            },
          });
        final c = makeContainer(
          tokens: MemoryTokenStore('zm_1'),
          adapter: adapter,
        );
        c.listen(consentGateProvider, (_, _) {});
        await c.read(sessionControllerProvider.future);
        await pumpEventQueue();
        expect(c.read(consentGateProvider).version, '2026-10-22');
        expect(c.read(consentGateProvider).needed, isFalse);
        // Two refusals at once share one `me` call.
        await Future.wait([
          expectLater(
            c.read(memberChatApiProvider).conversations(),
            throwsA(isA<ConsentRequiredError>()),
          ),
          expectLater(
            c.read(memberChatApiProvider).conversations(),
            throwsA(isA<ConsentRequiredError>()),
          ),
        ]);
        await pumpEventQueue();
        expect(adapter.sent('GET', '/api/member/me/'), hasLength(2));
        expect(c.read(consentGateProvider).needed, isTrue);
        expect(c.read(consentGateProvider).version, '2027-01-05');
        expect(await c.read(consentGateProvider.notifier).accept(), isTrue);
        expect(adapter.sent('POST', '/api/member/consent/').single.data, {
          'version': '2027-01-05',
        });
        expect(c.read(consentGateProvider).needed, isFalse);
      },
    );

    test('a 403 right after sign-in also reads the new version', () async {
      final adapter = ScriptAdapter()
        ..on('GET', '/api/member/chat/', 403, {'code': 'consent_required'})
        ..on(
          'GET',
          '/api/member/me/',
          200,
          meJson(needs: true, version: '2027-01-05'),
        );
      final c = makeContainer(tokens: MemoryTokenStore(), adapter: adapter);
      c.listen(consentGateProvider, (_, _) {});
      await c.read(sessionControllerProvider.future);
      c
          .read(consentGateProvider.notifier)
          .fromSignIn(
            const Consent(needsAcceptance: false, currentVersion: '2026-10-22'),
          );
      await c.read(sessionControllerProvider.notifier).signIn('zm_1');
      await expectLater(
        c.read(memberChatApiProvider).conversations(),
        throwsA(isA<ConsentRequiredError>()),
      );
      await pumpEventQueue();
      expect(c.read(consentGateProvider).version, '2027-01-05');
    });

    // Review a1a #9: a cold start holds splash (and live) until the first
    // notice check answers, fails, or the wait runs out.
    test('opening signed in: unchecked until me answers; signed out and '
        'sign-in are checked', () async {
      final adapter = ScriptAdapter()
        ..on('GET', '/api/member/me/', 200, meJson(needs: false));
      final c = makeContainer(
        tokens: MemoryTokenStore('zm_1'),
        adapter: adapter,
      );
      c.listen(consentGateProvider, (_, _) {});
      expect(c.read(consentGateProvider).checked, isFalse);
      await c.read(sessionControllerProvider.future);
      await pumpEventQueue();
      expect(c.read(consentGateProvider).checked, isTrue);
      expect(c.read(consentGateProvider).needed, isFalse);

      // Offline at open: checked once the call fails.
      final offline = makeContainer(
        tokens: MemoryTokenStore('zm_1'),
        adapter: StubAdapter(503),
      );
      offline.listen(consentGateProvider, (_, _) {});
      await offline.read(sessionControllerProvider.future);
      await pumpEventQueue();
      expect(offline.read(consentGateProvider).checked, isTrue);

      // Sign-in answers the question itself.
      final fresh = makeContainer(tokens: MemoryTokenStore());
      fresh.listen(consentGateProvider, (_, _) {});
      await fresh.read(sessionControllerProvider.future);
      fresh
          .read(consentGateProvider.notifier)
          .fromSignIn(const Consent(needsAcceptance: false));
      expect(fresh.read(consentGateProvider).checked, isTrue);
    });

    test(
      'a me check that never answers stops holding after the wait',
      () async {
        final c = makeContainer(
          tokens: MemoryTokenStore('zm_1'),
          adapter: HangingAdapter(),
          consentWait: const Duration(milliseconds: 30),
        );
        c.listen(consentGateProvider, (_, _) {});
        await c.read(sessionControllerProvider.future);
        await pumpEventQueue();
        expect(c.read(consentGateProvider).checked, isFalse);
        await Future<void>.delayed(const Duration(milliseconds: 60));
        expect(c.read(consentGateProvider).checked, isTrue);
      },
    );

    test('signing out clears the gate; the business app has none', () async {
      final c = makeContainer(tokens: MemoryTokenStore('zm_1'));
      c.listen(consentGateProvider, (_, _) {});
      await c.read(sessionControllerProvider.future);
      c
          .read(consentGateProvider.notifier)
          .fromSignIn(
            const Consent(needsAcceptance: true, currentVersion: '2026-10-22'),
          );
      expect(c.read(consentGateProvider).needed, isTrue);
      await c.read(sessionControllerProvider.notifier).signOut();
      expect(c.read(consentGateProvider).needed, isFalse);

      final business = makeContainer(
        tokens: MemoryTokenStore('tok'),
        environment: AppEnvironment.resolve(
          kind: AppKind.business,
          flavorName: 'dev',
          appVersion: '0.1.0',
          buildNumber: '1',
        ),
      );
      expect(business.read(consentGateProvider).needed, isFalse);
    });
  });

  group('version gate (MB7)', () {
    test(
      'GET /api/app/version/ sends this build; required and suggested',
      () async {
        final adapter = ScriptAdapter()
          ..on('GET', '/api/app/version/', 200, {
            'app': 'zinwe',
            'platform': 'android',
            'min_version': '1.7.0',
            'latest_version': '1.7.2',
            'update': 'suggested',
            'store_url':
                'https://play.google.com/store/apps/details?id=io.zinwe.app',
            'message': '',
          })
          ..on('GET', '/api/app/version/', 200, {
            'update': 'required',
            'min_version': '1.8.0',
          });
        final c = makeContainer(tokens: MemoryTokenStore(), adapter: adapter);
        await c.read(versionGateProvider.notifier).check();
        expect(adapter.requests.single.queryParameters, {
          'app': 'zinwe',
          'platform': 'android',
          'version': '0.1.0',
        });
        expect(c.read(versionGateProvider).suggested, isTrue);
        expect(c.read(versionGateProvider).required, isFalse);
        await c.read(versionGateProvider.notifier).check();
        expect(c.read(versionGateProvider).required, isTrue);
        expect(c.read(versionGateProvider).minVersion, '1.8.0');
      },
    );

    test('L78(1): chat_client_ref_dedupe is on only when the server says '
        'true; a later check without it turns it off', () async {
      final adapter = ScriptAdapter()
        ..on('GET', '/api/app/version/', 200, {
          'update': 'none',
          'chat_client_ref_dedupe': true,
        })
        ..on('GET', '/api/app/version/', 200, {
          'update': 'none',
          'chat_client_ref_dedupe': 'true',
        })
        ..on('GET', '/api/app/version/', 200, {'update': 'none'});
      final c = makeContainer(tokens: MemoryTokenStore(), adapter: adapter);
      expect(c.read(versionGateProvider).chatClientRefDedupe, isFalse);
      await c.read(versionGateProvider.notifier).check();
      expect(c.read(versionGateProvider).chatClientRefDedupe, isTrue);
      await c.read(versionGateProvider.notifier).check();
      expect(c.read(versionGateProvider).chatClientRefDedupe, isFalse);
      await c.read(versionGateProvider.notifier).check();
      expect(c.read(versionGateProvider).chatClientRefDedupe, isFalse);
    });

    test('any 426 turns the update screen on; offline checks change '
        'nothing', () async {
      final adapter = ScriptAdapter()
        ..on('GET', '/api/member/me/', 426, {
          'code': 'update_required',
          'detail': 'Update Zinwe to keep going.',
          'min_version': '1.7.2',
          'latest_version': '1.7.3',
          'store_url': 'https://play.google.com/x',
        });
      final c = makeContainer(
        tokens: MemoryTokenStore('zm_1'),
        adapter: adapter,
      );
      c.listen(versionGateProvider, (_, _) {});
      await c.read(versionGateProvider.notifier).check(); // 404: ignored
      expect(c.read(versionGateProvider).required, isFalse);
      await expectLater(
        c.read(memberSessionsApiProvider).me(),
        throwsA(isA<UpdateRequiredError>()),
      );
      await pumpEventQueue();
      final gate = c.read(versionGateProvider);
      expect(gate.required, isTrue);
      expect(gate.minVersion, '1.7.2');
      expect(gate.storeUrl, 'https://play.google.com/x');
      expect(gate.message, 'Update Zinwe to keep going.');
    });
  });

  group('sign out', () {
    test('business app sign-out: only this phone\'s push row goes, never '
        '/api/auth/logout/ (L54, V15); offline still signs out', () async {
      final adapter = ScriptAdapter()
        ..on('DELETE', '/api/push/device/', 204)
        ..on('DELETE', '/api/push/device/', 502);
      final tokens = MemoryTokenStore('tok');
      final c = makeContainer(
        tokens: tokens,
        adapter: adapter,
        environment: AppEnvironment.resolve(
          kind: AppKind.business,
          flavorName: 'dev',
          appVersion: '0.1.0',
          buildNumber: '1',
        ),
      );
      await c.read(sessionControllerProvider.future);
      await c.read(sessionControllerProvider.notifier).signOut();
      expect(
        [for (final r in adapter.requests) '${r.method} ${r.path}'],
        ['DELETE /api/push/device/'],
      );
      final body = adapter.requests.single.data as Map;
      expect(body['app'], 'zinwe_business');
      expect(body['install_id'], isNotEmpty);
      expect(await tokens.read(), isNull);

      await c.read(sessionControllerProvider.notifier).signIn('tok2');
      await c.read(sessionControllerProvider.notifier).signOut();
      expect(await tokens.read(), isNull, reason: 'a 502 still signs out');
    });

    test('sign out everywhere: server first, then this phone; offline '
        'keeps the phone signed in', () async {
      final adapter = ScriptAdapter()
        ..on('POST', '/api/member/sessions/sign-out-all/', 502);
      final tokens = MemoryTokenStore('zm_1');
      final c = makeContainer(tokens: tokens, adapter: adapter);
      await c.read(sessionControllerProvider.future);
      await expectLater(
        c.read(sessionControllerProvider.notifier).signOutEverywhere(),
        throwsA(isA<ApiError>()),
      );
      expect(await tokens.read(), 'zm_1', reason: 'a failure changes nothing');
      adapter.on('POST', '/api/member/sessions/sign-out-all/', 200, {
        'signed_out': 3,
      });
      await c.read(sessionControllerProvider.notifier).signOutEverywhere();
      expect(
        adapter.sent('POST', '/api/member/sessions/sign-out-all/').last.data,
        {'keep_current': false},
      );
      expect(await tokens.read(), isNull);
    });

    test('the live channel can end the session with a code', () async {
      final tokens = MemoryTokenStore('zm_1');
      final c = makeContainer(tokens: tokens);
      await c.read(sessionControllerProvider.future);
      await c
          .read(sessionControllerProvider.notifier)
          .serverEnded('session_revoked');
      expect(
        c.read(sessionControllerProvider).value,
        const SessionSignedOut(reason: 'session_revoked'),
      );
      expect(await tokens.read(), isNull);
    });
  });
}
