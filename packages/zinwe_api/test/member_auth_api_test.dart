import 'package:test/test.dart';
import 'package:zinwe_api/zinwe_api.dart';

import 'support/fake_adapter.dart';

const _client = ClientInfo(
  app: 'zinwe',
  platform: 'android',
  deviceName: 'Pixel 8',
  osVersion: 'Android 15',
  appVersion: '1.7.0',
  installId: '7d0c2f0e-0000-4000-8000-000000000001',
);

Map<String, Object?> _signedInJson() => {
  'token': 'zm_9fK',
  'session': {
    'id': 'a1b2',
    'app': 'zinwe',
    'platform': 'android',
    'device_name': 'Pixel 8',
    'app_version': '1.7.0',
    'signed_in_at': '2026-12-10T09:30:00Z',
    'last_used_at': '2026-12-10T09:30:00Z',
    'current': true,
  },
  'member': {
    'id': 34,
    'name': 'Karan Mehta',
    'email': 'karan@acme.in',
    'role': 'design',
    'picture_url': '/api/devices/pictures/x.jpg',
  },
  'company': {'name': 'Acme Design', 'owner_first_name': 'Ananya'},
  'consent': {
    'version': null,
    'accepted_at': null,
    'current_version': '2026-12-20',
    'needs_acceptance': true,
    'notice_url': '/legal/member-notice',
  },
};

void main() {
  late Harness h;
  late MemberAuthApi api;

  setUp(() {
    h = Harness(token: null);
    api = MemberAuthApi(h.http);
  });

  test('requestCode posts the email without a token', () async {
    h.adapter.reply(200, {
      'detail': 'If this email belongs to a Zinwe team member, we sent a code.',
      'retry_after': 60,
    });
    final res = await api.requestCode('karan@acme.in');

    expect(h.adapter.last.method, 'POST');
    expect(h.adapter.last.path, '/api/member/auth/code/');
    expect(h.adapter.last.data, {'email': 'karan@acme.in'});
    expect(h.adapter.last.headers.containsKey('Authorization'), isFalse);
    expect(res.retryAfter, 60);
  });

  test('verify sends ClientInfo in snake case and parses SignedIn', () async {
    h.adapter.reply(200, _signedInJson());
    final res = await api.verify(
      email: 'karan@acme.in',
      code: '481516',
      client: _client,
    );

    expect(h.adapter.last.data, {
      'email': 'karan@acme.in',
      'code': '481516',
      'client': {
        'app': 'zinwe',
        'platform': 'android',
        'device_name': 'Pixel 8',
        'os_version': 'Android 15',
        'app_version': '1.7.0',
        'install_id': '7d0c2f0e-0000-4000-8000-000000000001',
      },
    });
    final signedIn = (res as VerifySignedIn).signedIn;
    expect(signedIn.token, 'zm_9fK');
    expect(signedIn.member.name, 'Karan Mehta');
    expect(signedIn.company.ownerFirstName, 'Ananya');
    expect(signedIn.session.current, isTrue);
    expect(signedIn.session.signedInAt, DateTime.utc(2026, 12, 10, 9, 30));
    expect(signedIn.consent.needsAcceptance, isTrue);
    expect(signedIn.toString(), isNot(contains('zm_9fK')));
  });

  test('verify parses the company choice (name or object)', () async {
    h.adapter.reply(200, {
      'choose': [
        {'member_id': 34, 'company': 'Acme Design', 'owner_first_name': 'A'},
        {
          'member_id': 51,
          'company': {'name': 'Kitecrest'},
        },
      ],
      'pick_token': 'pk_1',
      'expires_in': 300,
    });
    final res = await api.verify(email: 'k@x.in', code: '1', client: _client);

    final choice = res as VerifyChooseCompany;
    expect(choice.pickToken, 'pk_1');
    expect(choice.choose.map((c) => c.companyName), [
      'Acme Design',
      'Kitecrest',
    ]);
    expect(choice.choose.last.memberId, 51);
  });

  test('verify maps invalid_code', () async {
    h.adapter.reply(400, {'code': 'invalid_code', 'detail': 'Wrong code.'});
    await expectLater(
      api.verify(email: 'k@x.in', code: '000000', client: _client),
      throwsA(
        isA<HttpStatusError>().having((e) => e.code, 'code', 'invalid_code'),
      ),
    );
  });

  test('select sends the pick token and member id', () async {
    h.adapter.reply(200, _signedInJson());
    final res = await api.select(
      pickToken: 'pk_1',
      memberId: 34,
      client: _client,
    );
    expect(h.adapter.last.path, '/api/member/auth/select/');
    expect(h.adapter.last.data, containsPair('pick_token', 'pk_1'));
    expect(h.adapter.last.data, containsPair('member_id', 34));
    expect(res.member.id, 34);
  });

  test('acceptConsent and logout use the member token', () async {
    h
      ..token = 'zm_9fK'
      ..adapter.reply(200, {
        'consent': {
          'version': '2026-12-20',
          'current_version': '2026-12-20',
          'needs_acceptance': false,
        },
      })
      ..adapter.reply(204);

    final consent = await api.acceptConsent('2026-12-20');
    expect(consent.needsAcceptance, isFalse);
    expect(h.adapter.last.headers['Authorization'], 'Member zm_9fK');

    await api.logout();
    expect(h.adapter.last.path, '/api/member/auth/logout/');
    expect(h.adapter.last.headers['Authorization'], 'Member zm_9fK');
  });

  test('a wrong shape becomes ResponseFormatError', () async {
    h.adapter
      ..reply(200, {'token': 'zm_1'})
      ..reply(200, ['not', 'an', 'object']);
    await expectLater(
      api.verify(email: 'k@x.in', code: '1', client: _client),
      throwsA(isA<ResponseFormatError>()),
    );
    await expectLater(
      api.requestCode('k@x.in'),
      throwsA(isA<ResponseFormatError>()),
    );
  });
}
