// MB6 / core §5.5: the Approve / Decline tap, answered from the background
// isolate with only_if_pending, and the notification replaced with what
// happened.
import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_core/testing.dart';
import 'package:zinwe_core/zinwe_core.dart';

import '../support/harness.dart';

void main() {
  const tap = ApprovalTap(
    app: AppKind.business,
    tag: 'approval-981',
    workLogId: 981,
    approve: true,
    title: 'Emily Carter asks for a break',
    link: '/activity?member=34',
  );
  const decline = ApprovalTap(
    app: AppKind.business,
    tag: 'approval-981',
    workLogId: 981,
    approve: false,
    title: 'Emily Carter asks for a break',
  );

  (ApprovalDecider, ScriptAdapter, FakeNotifyBridge) decider() {
    final adapter = ScriptAdapter();
    final http = ZinweHttp(
      baseUrl: Uri.parse('https://dev.backend.zinwe.io'),
      identity: const AppIdentity(
        app: 'zinwe_business',
        version: '2.0.0',
        build: '1',
        platform: 'android',
      ),
      scheme: AuthScheme.owner,
      readToken: () async => 'ot_1',
      retryPolicy: RetryPolicy.none,
      adapter: adapter,
    );
    addTearDown(http.close);
    final bridge = FakeNotifyBridge();
    return (
      ApprovalDecider(api: OwnerApprovalsApi(http), bridge: bridge),
      adapter,
      bridge,
    );
  }

  const path = '/api/devices/work-log/981/decision/';

  test('Approve → POST approved with only_if_pending and the owner token; '
      'the notification says "Approved" with no actions', () async {
    final (d, adapter, bridge) = decider();
    adapter.on('POST', path, 200, {'id': 981, 'approval': 'approved'});
    expect(await d.answer(tap), ApprovalResult.approved);
    final sent = adapter.requests.single;
    expect(sent.data, {'decision': 'approved', 'only_if_pending': true});
    expect(sent.headers['Authorization'], 'Token ot_1');
    expect(sent.headers['X-Zinwe-App'], isNotNull);
    final n = bridge.shown.single;
    expect(
      (n.tag, n.title, n.body),
      ('approval-981', 'Approved', 'Emily Carter asks for a break'),
    );
    expect(n.toMap().containsKey('workLogId'), isFalse);
    expect(n.link, '/activity?member=34');
  });

  test('Decline → denied; "Declined"', () async {
    final (d, adapter, bridge) = decider();
    adapter.on('POST', path, 200, {'id': 981, 'approval': 'denied'});
    expect(await d.answer(decline), ApprovalResult.declined);
    expect((adapter.requests.single.data as Map)['decision'], 'denied');
    expect(bridge.shown.single.title, 'Declined');
  });

  test('409 already_decided → "Already approved / declined / answered", '
      'nothing changed', () async {
    for (final (approval, title) in [
      ('approved', 'Already approved'),
      ('denied', 'Already declined'),
      ('', 'Already answered'),
    ]) {
      final (d, adapter, bridge) = decider();
      adapter.on('POST', path, 409, {
        'code': 'already_decided',
        'approval': approval,
        'detail': 'Already answered.',
      });
      expect(await d.answer(tap), ApprovalResult.alreadyAnswered);
      expect(bridge.shown.single.title, title);
      expect(bridge.shown.single.body, contains('Nothing changed.'));
    }
  });

  test('401 → sign in first; 5xx → open the app; never retried', () async {
    var (d, adapter, bridge) = decider();
    adapter.on('POST', path, 401, {'detail': 'Invalid token.'});
    expect(await d.answer(tap), ApprovalResult.signedOut);
    expect(bridge.shown.single.body, contains('Sign in'));

    (d, adapter, bridge) = decider();
    adapter.on('POST', path, 502);
    expect(await d.answer(tap), ApprovalResult.failed);
    expect(adapter.requests, hasLength(1));
    expect(bridge.shown.single.title, "Couldn't send your answer");
  });

  test('the tap handed over by the native receiver is read safely', () {
    final t = ApprovalTap.fromMap({
      'app': 'zinwe_business',
      'tag': 'approval-981',
      'workLogId': 981,
      'action': 'decline',
      'title': 'Emily Carter asks for a break',
      'link': '/activity?member=34',
      'approvalType': 'break',
      'locked': false,
    })!;
    expect((t.app, t.workLogId, t.approve), (AppKind.business, 981, false));
    expect((t.type, t.locked), ('break', false));
    expect(ApprovalTap.fromMap(null), isNull);
    expect(ApprovalTap.fromMap({'tag': 'x'}), isNull);
  });

  test('a tap with no plain "locked: false" counts as locked (fail '
      'closed)', () {
    for (final locked in [null, true, 'false', 0]) {
      final t = ApprovalTap.fromMap({
        'tag': 'approval-981',
        'workLogId': 981,
        'action': 'approve',
        'locked': ?locked,
      })!;
      expect(t.locked, isTrue, reason: '$locked');
    }
  });

  test('tapped on a locked phone (Android 7–11 ignore '
      'setAuthenticationRequired): nothing is sent; the ask is drawn again '
      'with its buttons and "Unlock your phone to answer" (a1c #12)', () async {
    final (d, adapter, bridge) = decider();
    final locked = ApprovalTap.fromMap({
      'app': 'zinwe_business',
      'tag': 'approval-981',
      'workLogId': 981,
      'action': 'approve',
      'title': 'Emily Carter asks for a break',
      'link': '/activity?member=34',
      'approvalType': 'break',
      'locked': true,
    })!;
    expect(await d.answer(locked), ApprovalResult.locked);
    expect(adapter.requests, isEmpty, reason: 'the owner token is never used');
    final n = bridge.shown.single;
    expect(
      (n.tag, n.title, n.body),
      (
        'approval-981',
        'Emily Carter asks for a break',
        'Unlock your phone to answer.',
      ),
    );
    expect(n.toMap()['workLogId'], 981, reason: 'answerable once unlocked');
    expect(n.toMap()['approvalType'], 'break');
  });

  test('locked, with no type known: drawn again without buttons', () async {
    final (d, adapter, bridge) = decider();
    final locked = ApprovalTap.fromMap({
      'tag': 'approval-981',
      'workLogId': 981,
      'action': 'decline',
      'locked': true,
    })!;
    expect(await d.answer(locked), ApprovalResult.locked);
    expect(adapter.requests, isEmpty);
    expect(bridge.shown.single.toMap().containsKey('workLogId'), isFalse);
    expect(bridge.shown.single.title, 'New request');
  });
}
