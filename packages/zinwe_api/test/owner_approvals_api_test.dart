// MB6 / core §5.5: the owner's answer from a notification action.
import 'package:test/test.dart';
import 'package:zinwe_api/zinwe_api.dart';

import 'support/fake_adapter.dart';

void main() {
  Harness owner() => Harness(token: 'ot_1', scheme: AuthScheme.owner);

  test(
    'approve sends approved + only_if_pending to the WorkLog route',
    () async {
      final h = owner()
        ..adapter.reply(200, {'id': 981, 'approval': 'approved'});
      final d = await OwnerApprovalsApi(h.http).decide(981, approve: true);
      expect(h.adapter.last.method, 'POST');
      expect(h.adapter.last.path, '/api/devices/work-log/981/decision/');
      expect(h.adapter.last.data, {
        'decision': 'approved',
        'only_if_pending': true,
      });
      expect((d.outcome, d.approval), (ApprovalOutcome.saved, 'approved'));
    },
  );

  test('decline sends denied', () async {
    final h = owner()..adapter.reply(200, {'id': 981, 'approval': 'denied'});
    final d = await OwnerApprovalsApi(h.http).decide(981, approve: false);
    expect((h.adapter.last.data as Map)['decision'], 'denied');
    expect(d.approval, 'denied');
  });

  test('409 already_decided → alreadyDecided with the current state', () async {
    final h = owner()
      ..adapter.reply(409, {
        'code': 'already_decided',
        'approval': 'denied',
        'detail': 'Already answered.',
      });
    final d = await OwnerApprovalsApi(h.http).decide(981, approve: true);
    expect((d.outcome, d.approval), (ApprovalOutcome.alreadyDecided, 'denied'));
  });

  test('other errors are thrown as they are', () async {
    final h = owner()..adapter.reply(404, {'detail': 'Not found.'});
    await expectLater(
      OwnerApprovalsApi(h.http).decide(981, approve: true),
      throwsA(isA<HttpStatusError>()),
    );
  });
}
