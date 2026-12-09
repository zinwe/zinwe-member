import 'dart:async';

import 'package:dio/dio.dart';
import 'package:test/test.dart';
import 'package:zinwe_api/zinwe_api.dart';

import 'support/fake_adapter.dart';

void main() {
  group('SignOutReason', () {
    test('maps every core §4.2 code and keeps unknown ones', () {
      expect(SignOutReason.fromCode(null), SignOutReason.signedOut);
      expect(SignOutReason.fromCode('signed_out'), SignOutReason.signedOut);
      expect(
        SignOutReason.fromCode('session_revoked'),
        SignOutReason.sessionRevoked,
      );
      expect(
        SignOutReason.fromCode('session_expired'),
        SignOutReason.sessionExpired,
      );
      expect(
        SignOutReason.fromCode('app_access_off'),
        SignOutReason.appAccessOff,
      );
      expect(
        SignOutReason.fromCode('member_inactive'),
        SignOutReason.memberInactive,
      );
      expect(SignOutReason.fromCode('something_new'), SignOutReason.other);
    });
  });

  group('ApiProblem', () {
    test('every error kind maps to one app state', () {
      expect(
        const NetworkError(NetworkFailure.offline).problem,
        ApiProblem.offline,
      );
      expect(const UnauthorizedError().problem, ApiProblem.signedOut);
      expect(const ConsentRequiredError().problem, ApiProblem.consentRequired);
      expect(const UpdateRequiredError().problem, ApiProblem.updateRequired);
      expect(const ThrottledError().problem, ApiProblem.throttled);
      expect(const ResponseFormatError('x').problem, ApiProblem.badAnswer);
      ApiProblem of(int status) => HttpStatusError(statusCode: status).problem;
      expect(of(404), ApiProblem.notFound);
      expect(of(410), ApiProblem.notFound);
      expect(of(409), ApiProblem.conflict);
      expect(of(400), ApiProblem.invalid);
      expect(of(403), ApiProblem.forbidden);
      expect(of(502), ApiProblem.server);
    });

    test('detailOr and fieldError read the server words', () {
      const error = HttpStatusError(
        statusCode: 400,
        body: {
          'version': ['Accept the current member notice (2026-10-22).'],
        },
      );
      expect(error.detailOr('Try again.'), 'Try again.');
      expect(error.fieldError('version'), contains('2026-10-22'));
      expect(error.fieldError('email'), isNull);
      expect(
        const HttpStatusError(statusCode: 409, detail: 'Busy').detailOr('x'),
        'Busy',
      );
    });
  });

  group('consent_required', () {
    test('403 consent_required is its own error and is announced', () async {
      final h = Harness()
        ..adapter.reply(403, {
          'code': 'consent_required',
          'detail': 'We updated the member notice.',
        });
      final signals = <ConsentRequiredError>[];
      h.http.consentRequired.listen(signals.add);

      await expectLater(
        h.http.get('/api/member/chat/'),
        throwsA(isA<ConsentRequiredError>()),
      );
      await Future<void>.delayed(Duration.zero);
      expect(signals, hasLength(1));
    });

    test(
      'other 403 codes stay HttpStatusError and are not announced',
      () async {
        final h = Harness()
          ..adapter.reply(403, {'code': 'files_need_pc', 'detail': 'From PC.'});
        final signals = <ConsentRequiredError>[];
        h.http.consentRequired.listen(signals.add);
        await expectLater(
          h.http.post('/api/member/chat/files/'),
          throwsA(
            isA<HttpStatusError>().having(
              (e) => e.code,
              'code',
              'files_need_pc',
            ),
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(signals, isEmpty);
      },
    );
  });

  group('request options', () {
    test('put and patch send JSON with the member token', () async {
      final h = Harness()
        ..adapter.reply(200, {'ok': true})
        ..adapter.reply(200, {'ok': true});
      await h.http.put('/api/push/device/', body: {'a': 1});
      expect(h.adapter.last.method, 'PUT');
      expect(h.adapter.last.headers['Authorization'], 'Member zm_test');
      await h.http.patch('/api/push/settings/', body: {'preview': false});
      expect(h.adapter.last.method, 'PATCH');
      expect(h.adapter.last.data, {'preview': false});
    });

    test(
      'an absolute URL with its own header goes without the token',
      () async {
        final h = Harness()..adapter.reply(200, {'events': <Object?>[]});
        await h.http.request(
          'GET',
          'https://dev.backend.zinwe.io/live/poll',
          authenticate: false,
          headers: {'Authorization': 'Live tk1'},
          receiveTimeout: const Duration(seconds: 40),
        );
        final sent = h.adapter.last;
        expect(sent.uri.toString(), 'https://dev.backend.zinwe.io/live/poll');
        expect(sent.headers['Authorization'], 'Live tk1');
        expect(sent.receiveTimeout, const Duration(seconds: 40));
        expect(sent.headers['X-Zinwe-App'], 'zinwe/1.7.0 (android; 42)');
      },
    );

    test('a cancelled request fails as NetworkError(cancelled)', () async {
      final h = Harness()..adapter.reply(200, {});
      final cancel = RequestCancel()..cancel();
      await expectLater(
        h.http.request('GET', '/api/live/config/', cancel: cancel),
        throwsA(
          isA<NetworkError>().having(
            (e) => e.failure,
            'failure',
            NetworkFailure.cancelled,
          ),
        ),
      );
      expect(cancel.isCancelled, isTrue);
    });

    test('reportUpdateRequired reaches the updateRequired listeners', () async {
      final h = Harness();
      final seen = <UpdateRequiredError>[];
      h.http.updateRequired.listen(seen.add);
      h.http.reportUpdateRequired(const UpdateRequiredError(minVersion: '2'));
      await Future<void>.delayed(Duration.zero);
      expect(seen.single.minVersion, '2');
    });
  });

  test('nothing is printed: tokens and bodies never reach a log', () async {
    final printed = <String>[];
    await runZoned(
      () async {
        final h = Harness(token: 'zm_secret_token')
          ..adapter.reply(200, {'token': 'zm_new_secret'})
          ..adapter.reply(400, {'detail': 'body secret'})
          ..adapter.fail(DioExceptionType.connectionError);
        await h.http.post('/api/member/auth/verify/', body: {'code': '482913'});
        await expectLater(
          h.http.post('/api/member/chat/1/messages/', body: {'body': 'hi'}),
          throwsA(isA<HttpStatusError>()),
        );
        await expectLater(
          h.http.get('/api/member/me/'),
          throwsA(isA<NetworkError>()),
        );
      },
      zoneSpecification: ZoneSpecification(
        print: (self, parent, zone, line) => printed.add(line),
      ),
    );
    expect(printed, isEmpty);
    expect(
      const HttpStatusError(statusCode: 400, body: {'b': 'secret'}).toString(),
      isNot(contains('secret')),
    );
  });
}
