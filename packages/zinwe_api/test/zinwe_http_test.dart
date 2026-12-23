import 'dart:io';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:test/test.dart';
import 'package:zinwe_api/zinwe_api.dart';

import 'support/fake_adapter.dart';

void main() {
  group('headers', () {
    test('sends X-Zinwe-App in the core §6 format', () async {
      final h = Harness()..adapter.reply(200, {'ok': true});
      await h.http.get('/api/member/me/');
      expect(
        h.adapter.last.headers['X-Zinwe-App'],
        'zinwe/1.7.0 (android; 42)',
      );
    });

    test('sends Member auth when a token is stored', () async {
      final h = Harness()..adapter.reply(200, {});
      await h.http.get('/api/member/me/');
      expect(h.adapter.last.headers['Authorization'], 'Member zm_test');
    });

    test('uses the Token scheme for the owner app', () async {
      final h = Harness(token: 'abc', scheme: AuthScheme.owner)
        ..adapter.reply(200, {});
      await h.http.get('/api/devices/members/');
      expect(h.adapter.last.headers['Authorization'], 'Token abc');
    });

    test('sends no auth when signed out or when the call opts out', () async {
      final h = Harness(token: null)..adapter.reply(200, {});
      await h.http.get('/api/app/version/');
      expect(h.adapter.last.headers.containsKey('Authorization'), isFalse);

      h
        ..token = 'zm_test'
        ..adapter.reply(200, {});
      await h.http.post('/api/member/auth/code/', authenticate: false);
      expect(h.adapter.last.headers.containsKey('Authorization'), isFalse);
    });

    test('returns null data for a 204', () async {
      final h = Harness()..adapter.reply(204);
      final res = await h.http.post('/api/member/auth/logout/');
      expect(res.statusCode, 204);
      expect(res.data, isNull);
    });
  });

  group('errors', () {
    test('401 on a request with a token signs out', () async {
      final h = Harness()
        ..adapter.reply(401, {
          'code': 'session_revoked',
          'detail': 'Signed out.',
        });
      final signals = <SignedOutSignal>[];
      h.http.signedOut.listen(signals.add);

      await expectLater(
        h.http.get('/api/member/me/'),
        throwsA(
          isA<UnauthorizedError>().having(
            (e) => e.code,
            'code',
            'session_revoked',
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(signals.single.code, 'session_revoked');
    });

    test('401 on a request without a token does not sign out', () async {
      final h = Harness(token: null)..adapter.reply(401, {});
      final signals = <SignedOutSignal>[];
      h.http.signedOut.listen(signals.add);

      await expectLater(
        h.http.get('/api/member/me/'),
        throwsA(isA<UnauthorizedError>()),
      );
      await Future<void>.delayed(Duration.zero);
      expect(signals, isEmpty);
    });

    test('426 becomes UpdateRequiredError and is announced', () async {
      final h = Harness()
        ..adapter.reply(426, {
          'code': 'update_required',
          'detail': 'Update Zinwe to keep going.',
          'min_version': '1.7.2',
          'latest_version': '1.8.0',
          'store_url':
              'https://play.google.com/store/apps/details?id=io.zinwe.app',
        });
      final updates = <UpdateRequiredError>[];
      h.http.updateRequired.listen(updates.add);

      await expectLater(
        h.http.get('/api/member/me/'),
        throwsA(
          isA<UpdateRequiredError>()
              .having((e) => e.minVersion, 'minVersion', '1.7.2')
              .having((e) => e.latestVersion, 'latestVersion', '1.8.0'),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(updates.single.storeUrl, contains('io.zinwe.app'));
    });

    test('429 carries retry_after', () async {
      final h = Harness()..adapter.reply(429, {'retry_after': 60});
      await expectLater(
        h.http.post('/api/member/auth/code/'),
        throwsA(
          isA<ThrottledError>().having(
            (e) => e.retryAfter,
            'retryAfter',
            const Duration(seconds: 60),
          ),
        ),
      );
    });

    test('a 503 keeps its Retry-After (C43 "ask later")', () async {
      final h = Harness(retryPolicy: RetryPolicy.none)
        ..adapter.reply(
          503,
          {'code': 'preview_busy'},
          {
            'retry-after': ['45'],
          },
        );
      await expectLater(
        h.http.get('/api/chat/preview/'),
        throwsA(
          isA<HttpStatusError>().having(
            (e) => e.retryAfter,
            'retryAfter',
            const Duration(seconds: 45),
          ),
        ),
      );
    });

    test('other statuses keep code, detail and body', () async {
      final h = Harness()
        ..adapter.reply(400, {'code': 'invalid_code', 'detail': 'Wrong code.'});
      await expectLater(
        h.http.post('/api/member/auth/verify/'),
        throwsA(
          isA<HttpStatusError>()
              .having((e) => e.statusCode, 'statusCode', 400)
              .having((e) => e.code, 'code', 'invalid_code')
              .having((e) => e.detail, 'detail', 'Wrong code.'),
        ),
      );
    });

    test('no connection becomes NetworkError.offline', () async {
      final h = Harness(retryPolicy: RetryPolicy.none)
        ..adapter.fail(DioExceptionType.connectionError);
      await expectLater(
        h.http.get('/api/member/me/'),
        throwsA(
          isA<NetworkError>().having(
            (e) => e.failure,
            'failure',
            NetworkFailure.offline,
          ),
        ),
      );
    });

    test('only a connection that never opened counts as never sent '
        '(a1b #3)', () {
      final o = RequestOptions(path: '/api/tasks/');
      NetworkError mapped(Object? error) => mapDioException(
        DioException.connectionError(
          requestOptions: o,
          reason: 'x',
          error: error,
        ),
      ) as NetworkError;
      // DNS / refused / no route while opening: nothing was written.
      final refused = mapped(const SocketException('Connection refused'));
      expect(
        (refused.failure, refused.beforeSend),
        (NetworkFailure.offline, true),
      );
      // The socket dropped after the request went out: it may have landed.
      final dropped = mapped(
        const HttpException(
          'Connection closed before full header was received',
        ),
      );
      expect(
        (dropped.failure, dropped.beforeSend),
        (NetworkFailure.offline, false),
      );
      expect(mapped(null).beforeSend, isFalse);
      expect(
        (mapDioException(
          DioException(requestOptions: o),
        ) as NetworkError).beforeSend,
        isFalse,
      );
    });

    test('a timeout becomes NetworkError.timeout', () async {
      final h = Harness()..adapter.fail(DioExceptionType.sendTimeout);
      await expectLater(
        h.http.post('/api/member/auth/code/'),
        throwsA(
          isA<NetworkError>().having(
            (e) => e.failure,
            'failure',
            NetworkFailure.timeout,
          ),
        ),
      );
    });
  });

  group('retries', () {
    test('a GET is retried after 503 and then succeeds', () async {
      final h = Harness()
        ..adapter.reply(503)
        ..adapter.reply(200, {'ok': true});
      final res = await h.http.get('/api/member/me/');
      expect(res.data, {'ok': true});
      expect(h.adapter.requests, hasLength(2));
      expect(h.sleeps, hasLength(1));
    });

    test('a GET is retried after a dropped connection', () async {
      final h = Harness()
        ..adapter.fail(DioExceptionType.connectionError)
        ..adapter.reply(200, {});
      await h.http.get('/api/member/sessions/');
      expect(h.adapter.requests, hasLength(2));
    });

    test('a GET gives up after maxRetries with the last error', () async {
      final h = Harness()
        ..adapter.reply(503)
        ..adapter.reply(502)
        ..adapter.reply(504);
      await expectLater(
        h.http.get('/api/member/me/'),
        throwsA(
          isA<HttpStatusError>().having((e) => e.statusCode, 'status', 504),
        ),
      );
      expect(h.adapter.requests, hasLength(3));
      expect(h.sleeps, hasLength(2));
    });

    test('a POST is never retried', () async {
      final h = Harness()..adapter.reply(503);
      await expectLater(
        h.http.post('/api/member/auth/code/'),
        throwsA(isA<HttpStatusError>()),
      );
      expect(h.adapter.requests, hasLength(1));
      expect(h.sleeps, isEmpty);
    });

    test('a GET sent with retry: false goes out once', () async {
      final h = Harness()
        ..adapter.reply(503)
        ..adapter.reply(200, {});
      await expectLater(
        h.http.get('/api/live/config/', retry: false),
        throwsA(isA<HttpStatusError>()),
      );
      expect(h.adapter.requests, hasLength(1));
      expect(h.sleeps, isEmpty);
    });

    test('a 4xx GET is not retried', () async {
      final h = Harness()..adapter.reply(404, {});
      await expectLater(
        h.http.get('/api/member/me/'),
        throwsA(isA<HttpStatusError>()),
      );
      expect(h.adapter.requests, hasLength(1));
    });

    test('backoff grows and stays under the cap', () {
      const policy = RetryPolicy(maxDelay: Duration(seconds: 1));
      final maxRandom = _MaxRandom();
      expect(policy.delayFor(1, maxRandom), const Duration(milliseconds: 400));
      expect(policy.delayFor(2, maxRandom), const Duration(milliseconds: 800));
      expect(policy.delayFor(5, maxRandom), const Duration(seconds: 1));
    });
  });
}

/// Always returns the top of the range, so delays are deterministic.
final class _MaxRandom implements Random {
  @override
  double nextDouble() => 1;

  @override
  bool nextBool() => true;

  @override
  int nextInt(int max) => max - 1;
}
