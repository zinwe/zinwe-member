import 'package:test/test.dart';
import 'package:zinwe_api/zinwe_api.dart';

import 'support/fake_adapter.dart';

void main() {
  late Harness h;
  late MemberSessionsApi api;

  setUp(() {
    h = Harness();
    api = MemberSessionsApi(h.http);
  });

  test('me keeps every switch off when the server omits it', () async {
    h.adapter.reply(200, {
      'member': {'id': 34, 'name': 'Karan Mehta'},
      'company': {'name': 'Acme Design'},
      'session': {'id': 'a1b2'},
      'consent': {'current_version': '2026-12-20', 'needs_acceptance': false},
    });
    final me = await api.me();

    expect(me.features, isEmpty);
    expect(me.push.enabled, isFalse);
    expect(me.filesSend, FilesSend.none);
    expect(me.workTab.enabled, isFalse);
    expect(me.session.current, isFalse);
  });

  test('me reads the switches and tolerates unknown values', () async {
    h.adapter.reply(200, {
      'member': {'id': 34, 'name': 'Karan Mehta'},
      'company': {'name': 'Acme Design'},
      'session': {'id': 'a1b2', 'current': true},
      'consent': {'current_version': '2026-12-20', 'needs_acceptance': false},
      'features': ['team_chat'],
      'push': {'enabled': true},
      'files_send': 'something_new',
      'work_tab': {'enabled': true, 'alerts': false, 'ask': true},
    });
    final me = await api.me();

    expect(me.features, ['team_chat']);
    expect(me.push.enabled, isTrue);
    expect(me.filesSend, FilesSend.none);
    expect(me.workTab.ask, isTrue);
  });

  test('list, revoke and sign out everywhere', () async {
    h.adapter
      ..reply(200, [
        {'id': 'a1b2', 'current': true},
        {'id': 'c3d4', 'device_name': 'Chrome'},
      ])
      ..reply(204)
      ..reply(200, {'signed_out': 3});

    final sessions = await api.list();
    expect(sessions.map((s) => s.id), ['a1b2', 'c3d4']);

    await api.revoke('c3d4');
    expect(h.adapter.last.method, 'DELETE');
    expect(h.adapter.last.path, '/api/member/sessions/c3d4/');

    expect(await api.signOutAll(), 3);
    expect(h.adapter.last.data, {'keep_current': false});
  });

  test('AppVersionApi asks without a token', () async {
    h.adapter.reply(200, {
      'app': 'zinwe',
      'platform': 'android',
      'min_version': '1.7.0',
      'latest_version': '1.8.0',
      'update': 'suggested',
    });
    final info = await AppVersionApi(h.http).check(testIdentity);

    expect(h.adapter.last.queryParameters, {
      'app': 'zinwe',
      'platform': 'android',
      'version': '1.7.0',
    });
    expect(h.adapter.last.headers.containsKey('Authorization'), isFalse);
    expect(info.update, UpdateAdvice.suggested);
  });

  test('OwnerAuthApi.logout uses the owner Token scheme', () async {
    final owner = Harness(token: 'abc', scheme: AuthScheme.owner)
      ..adapter.reply(204);
    await OwnerAuthApi(owner.http).logout();
    expect(owner.adapter.last.path, '/api/auth/logout/');
    expect(owner.adapter.last.headers['Authorization'], 'Token abc');
  });
}
