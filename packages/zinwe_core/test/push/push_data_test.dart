// MB6 / core §5.4–§5.5: the FCM data the server sends.
import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_core/testing.dart';
import 'package:zinwe_core/zinwe_core.dart';

/// Signed in to Zinwe Business as `o12` on this phone.
PushAudience owner12({String? token = 'ot_1', String? subject = 'o12'}) =>
    PushAudience(
      app: AppKind.business,
      tokens: MemoryTokenStore(token),
      store: MemoryKeyValueStore({
        PushAudience.subjectKey(AppKind.business): ?subject,
      }),
    );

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

  test('a leave ask is never answerable, even with both actions (its id '
      'must never reach the WorkLog decision route, a1c #15)', () {
    final leave = ApprovalAsk.parse(
      '{"type":"leave","id":7,"actions":["approve","decline"]}',
    )!;
    expect(leave.answerable, isFalse);
    for (final type in ['break', 'logout']) {
      expect(
        ApprovalAsk.parse(
          '{"type":"$type","id":7,"actions":["approve","decline"]}',
        )!.answerable,
        isTrue,
        reason: type,
      );
    }
    expect(
      ApprovalAsk.parse(
        '{"type":"other","id":7,"actions":["approve","decline"]}',
      )!.answerable,
      isFalse,
    );
    final drawn = notificationFor(
      PushData.parse({
        ...approvalData,
        'approval': '{"type":"leave","id":7,"actions":["approve","decline"]}',
      })!,
    )!;
    expect(drawn.toMap().containsKey('workLogId'), isFalse);
  });

  test('subjects name their app (a1c #13)', () {
    expect(appForSubject('o12'), AppKind.business);
    expect(appForSubject('m34'), AppKind.member);
    for (final s in [null, '', 'o', 'x12', 'oabc']) {
      expect(appForSubject(s), isNull, reason: '$s');
    }
  });

  test('a data-only approval draws a notification with Approve / Decline on '
      'its channel, private on the lock screen', () async {
    final bridge = FakeNotifyBridge();
    await showDataOnly(
      PushData.parse(approvalData)!,
      bridge,
      audience: owner12(),
    );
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
      audience: owner12(),
    );
    expect(bridge.shown.single.channel, 'quiet');
    await showDataOnly(
      PushData.parse({'kind': 'chat', 'link': '/chat/g/1'})!,
      bridge,
      audience: owner12(),
    );
    expect(bridge.shown, hasLength(1));
  });

  group('who may read a data-only push (a1c #13)', () {
    Future<LocalNotification> drawn(
      PushAudience? audience, [
      Map<String, Object?> data = approvalData,
    ]) async {
      final bridge = FakeNotifyBridge();
      await showDataOnly(PushData.parse(data)!, bridge, audience: audience);
      return bridge.shown.single;
    }

    void expectHidden(LocalNotification n) {
      expect(n.tag, 'approval-981', reason: 'still replaces its own tag');
      expect(n.title, 'New request');
      expect(n.body, 'Sign in to see this.');
      expect(n.link, isNull);
      expect(n.toMap().containsKey('workLogId'), isFalse, reason: 'no actions');
      expect('${n.toMap()}', isNot(contains('Karan')));
    }

    test('signed in as the subject: drawn in full', () async {
      final n = await drawn(owner12());
      expect(n.title, 'Karan wants to take a break');
      expect(n.toMap()['workLogId'], 981);
    });

    test('subject not learned yet: the signed-in token is the check', () async {
      final n = await drawn(owner12(subject: null));
      expect(n.title, 'Karan wants to take a break');
    });

    test('signed out on this phone: drawn hidden', () async {
      expectHidden(await drawn(owner12(token: null)));
    });

    test('for another account than the one registered here: hidden', () async {
      expectHidden(await drawn(owner12(subject: 'o99')));
    });

    test(
      'a subject for the other app, or none, or no audience: hidden',
      () async {
        expectHidden(
          await drawn(owner12(), {...approvalData, 'subject': 'm34'}),
        );
        final noSubject = Map<String, Object?>.of(approvalData)
          ..remove('subject');
        expectHidden(await drawn(owner12(), noSubject));
        expectHidden(await drawn(null));
      },
    );

    test('storage that throws counts as "no"', () async {
      final audience = PushAudience(
        app: AppKind.business,
        tokens: _ThrowingTokens(),
        store: MemoryKeyValueStore(),
      );
      expectHidden(await drawn(audience));
    });

    test('remember / forget keep the subject per app', () async {
      final kv = MemoryKeyValueStore();
      final a = PushAudience(
        app: AppKind.member,
        tokens: MemoryTokenStore('zm_1'),
        store: kv,
      );
      await a.remember('m34');
      expect(kv.values['zinwe.zinwe.push_subject'], 'm34');
      expect(
        await a.sees(PushData.parse({'kind': 'chat', 'subject': 'm34'})!),
        isTrue,
      );
      expect(
        await a.sees(PushData.parse({'kind': 'chat', 'subject': 'm35'})!),
        isFalse,
      );
      await a.forget();
      expect(kv.values, isEmpty);
    });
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

final class _ThrowingTokens implements TokenStore {
  @override
  Future<String?> read() => Future.error(StateError('keystore'));

  @override
  Future<void> write(String token) async {}

  @override
  Future<void> clear() async {}
}
