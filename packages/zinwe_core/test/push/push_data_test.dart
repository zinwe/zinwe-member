// MB6 / core §5.4–§5.5: the FCM data the server sends.
import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_core/testing.dart';
import 'package:zinwe_core/zinwe_core.dart';

void main() {
  const approvalData = {
    'v': '1',
    'kind': 'approval',
    'id': 'approval-981',
    'channel': 'approval',
    'title': 'Karan wants to take a break',
    'body': 'Lunch · back by 2',
    'link': '/activity?member=34',
    'subject': 'o12',
    'approval': '{"type":"break","id":981,"actions":["approve","decline"]}',
  };

  test('a notification-form push: kind, link and cursor; not data-only', () {
    final d = PushData.parse({
      'v': '1',
      'kind': 'chat',
      'id': 'chat-12-10241',
      'link': '/chat/g/12',
      'cursor': '10241',
      'subject': 'm34',
    })!;
    expect(
      (d.kind, d.link, d.cursor, d.subject),
      ('chat', '/chat/g/12', '10241', 'm34'),
    );
    expect(d.dataOnly, isFalse);
    expect(d.approval, isNull);
  });

  test('an owner approval (data-only): the ask is read from its JSON '
      'string', () {
    final d = PushData.parse(approvalData)!;
    expect(d.dataOnly, isTrue);
    expect(d.approval!.type, 'break');
    expect(d.approval!.workLogId, 981);
    expect(d.approval!.answerable, isTrue);
  });

  test('odd data never throws: no kind → not ours; a broken ask → none', () {
    expect(PushData.parse({'title': 'x'}), isNull);
    for (final raw in [
      '{',
      '[]',
      '{"type":"break"}',
      '{"type":"break","id":"x"}',
      '{"type":"break","id":0}',
      42,
    ]) {
      expect(
        PushData.parse({...approvalData, 'approval': raw})!.approval,
        isNull,
        reason: '$raw',
      );
    }
    final leave = ApprovalAsk.parse('{"type":"leave","id":7}')!;
    expect(leave.answerable, isFalse, reason: 'reserved, no actions');
  });

  test('a data-only approval draws a notification with Approve / Decline on '
      'its channel, private on the lock screen', () async {
    final bridge = FakeNotifyBridge();
    await showDataOnly(PushData.parse(approvalData)!, bridge);
    final n = bridge.shown.single;
    expect(n.tag, 'approval-981');
    expect(n.channel, 'approval');
    expect(n.publicTitle, 'New request');
    expect(n.toMap()['workLogId'], 981);
    expect(n.toMap()['approveLabel'], 'Approve');
    expect(n.toMap()['declineLabel'], 'Decline');
    expect(n.toMap()['kind'], 'approval');
  });

  test('inside quiet hours it goes on the quiet channel; a notification-form '
      'push is left to Android', () async {
    final bridge = FakeNotifyBridge();
    await showDataOnly(
      PushData.parse({...approvalData, 'channel': 'quiet'})!,
      bridge,
    );
    expect(bridge.shown.single.channel, 'quiet');
    await showDataOnly(
      PushData.parse({'kind': 'chat', 'link': '/chat/g/1'})!,
      bridge,
    );
    expect(bridge.shown, hasLength(1));
  });

  test('channels (§3.1): five per app, names per app, approval importance '
      'default for members and high for owners, quiet silent', () {
    final m = {for (final c in pushChannelsFor(AppKind.member)) c.id: c};
    final b = {for (final c in pushChannelsFor(AppKind.business)) c.id: c};
    expect(m.keys, ['chat', 'task', 'approval', 'alert', 'quiet']);
    expect(b.keys, m.keys);
    expect(m['approval']!.name, 'Break and log-out answers');
    expect(b['approval']!.name, 'Requests');
    expect(b['task']!.name, 'Tasks that need you');
    expect(m['alert']!.name, 'Alerts on your PC');
    expect(b['alert']!.name, 'PC alerts');
    expect(m['approval']!.importance, ChannelImportance.normal);
    expect(b['approval']!.importance, ChannelImportance.high);
    expect(m['chat']!.importance, ChannelImportance.high);
    expect(
      (m['quiet']!.importance, m['quiet']!.silent),
      (ChannelImportance.low, true),
    );
  });
}
