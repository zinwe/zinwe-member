import 'package:dio/dio.dart';
import 'package:test/test.dart';
import 'package:zinwe_api/zinwe_api.dart';

import 'support/fake_adapter.dart';

/// Shapes from the backend (`z_chat/services.py` `line_json` /
/// `conversation_json`, `z_chat/files.py` `file_json`,
/// `z_devices/serializers.py` `MessageSerializer`) and the member-api
/// contract (§4.1 WorkToday, §4.2 WorkAsk).
Map<String, Object?> line(int id, {Map<String, Object?>? file}) => {
  'id': id,
  'by': {'kind': 'member', 'member_id': 7, 'name': 'Karan'},
  'body': 'Can you check the logo?',
  'reply_to': {
    'id': 3,
    'by': {'kind': 'owner', 'member_id': null, 'name': 'Ananya Rao'},
    'body': 'New logo',
  },
  'task_id': null,
  'system': false,
  'edited': true,
  'edited_at': '2026-12-10T09:31:00.123456Z',
  'deleted': false,
  'at': '2026-12-10T09:30:00.120000Z',
  'seen_by': [
    {'member_id': null, 'name': 'Ananya'},
  ],
  'file': file,
};

const fileJson = <String, Object?>{
  'id': '0b7f3c2e-1111-4222-8333-944455556666',
  'name': 'logo.png',
  'size': 20480,
  'mime': 'image/png',
  'kind': 'image',
  'caption': '',
  'risky': false,
  'batch_id': null,
  'width': 640,
  'height': 480,
  'duration_s': null,
  'thumb_url': '/api/member/chat/files/0b7f/thumb/',
  'sender': {'name': 'Karan Mehta', 'first_name': 'Karan'},
  'mine': false,
  'available': true,
  'state': 'ok',
  'created_at': '2026-12-10T09:29:00Z',
  'expires_at': '2026-12-17T09:29:00Z',
  'expired': false,
};

void main() {
  group('MemberChatApi', () {
    test('C1 parses conversations (group and direct)', () async {
      final h = Harness()
        ..adapter.reply(200, [
          {
            'id': 12,
            'kind': 'group',
            'announce': false,
            'unread': 2,
            'last': {
              'text': 'Can you check',
              'by': 'Karan',
              'at': '2026-12-10T09:30:00Z',
              'task_id': null,
            },
            'last_message_at': '2026-12-10T09:30:00Z',
            'pinned': true,
            'muted': false,
            'read_only': false,
            'can_post': true,
            'name': 'Design team',
            'icon': 'palette',
            'member_id': null,
            'picture': null,
            'members': [
              {
                'member_id': 7,
                'name': 'Karan',
                'role': 'design',
                'picture': {'kind': 'avatar', 'key': 'fox'},
              },
            ],
          },
          {
            'id': 13,
            'kind': 'direct',
            'name': 'Meera',
            'member_id': 9,
            'picture': {
              'kind': 'photo',
              'url': '/api/devices/pictures/x.jpg',
              'updated_at': '2026-12-01T10:00:00Z',
            },
            'members': <Object?>[],
            'can_post': false,
            'read_only': true,
          },
        ]);
      final list = await MemberChatApi(h.http).conversations();
      expect(h.adapter.last.path, '/api/member/chat/');
      expect(list.first.kind, ConversationKind.group);
      expect(list.first.unread, 2);
      expect(list.first.members.single.picture?.kind, PictureKind.avatar);
      expect(list.first.last?.by, 'Karan');
      expect(list[1].kind, ConversationKind.direct);
      expect(list[1].readOnly, isTrue);
      expect(list[1].picture?.url, contains('pictures'));
    });

    test('C4 pages lines and parses Line with file and edited_at', () async {
      final h = Harness()..adapter.reply(200, [line(40, file: fileJson)]);
      final lines = await MemberChatApi(h.http).lines(12, after: 39);
      expect(h.adapter.last.path, '/api/member/chat/12/messages/');
      expect(h.adapter.last.queryParameters, {'after': 39});
      final l = lines.single;
      expect(l.by?.kind, ChatByKind.member);
      expect(l.replyTo?.by?.kind, ChatByKind.owner);
      expect(l.editedAt, DateTime.utc(2026, 12, 10, 9, 31, 0, 123, 456));
      expect(l.seenBy.single.memberId, isNull);
      expect(l.file?.sender?.firstName, 'Karan');
      expect(l.file?.available, isTrue);
    });

    test('C5 sends only the keys given, with client_ref', () async {
      final h = Harness()
        ..adapter.reply(201, {...line(41), 'client_ref': 'abc'});
      final sent = await MemberChatApi(h.http)
          .send(12, body: 'Hello', clientRef: 'abc');
      expect(h.adapter.last.data, {'body': 'Hello', 'client_ref': 'abc'});
      expect(sent.clientRef, 'abc');
    });

    test('C3 patches only the flags given; C8, C9, C10, C11', () async {
      final h = Harness()
        ..adapter.reply(200, {'id': 12, 'kind': 'group', 'muted': true})
        ..adapter.reply(200, {'ok': true})
        ..adapter.reply(201, {'id': 13, 'kind': 'direct'})
        ..adapter.reply(200, [
          {'member_id': 9, 'name': 'Meera', 'role': 'ops', 'direct_id': 13},
        ])
        ..adapter.reply(201, {'id': 5, 'ok': true});
      final chat = MemberChatApi(h.http);
      expect((await chat.setFlags(12, muted: true)).muted, isTrue);
      expect(h.adapter.last.data, {'muted': true});
      await chat.markRead(12);
      expect(h.adapter.last.path, '/api/member/chat/12/read/');
      expect((await chat.startDirect(9)).kind, ConversationKind.direct);
      expect(h.adapter.last.data, {'member_id': 9});
      expect((await chat.people()).single.directId, 13);
      expect(await chat.report(12, messageId: 41), 5);
    });

    test('A1–A3 admin chat: lines, send about a task, read', () async {
      final h = Harness()
        ..adapter.reply(200, [
          {
            'id': 501,
            'sender': 'owner',
            'channel': 'chat',
            'kind': 'task',
            'title': 'Logo',
            'body': null,
            'severity': '',
            'created_at': '2026-12-10T09:00:00Z',
            'read_by_owner': true,
            'read_by_member': false,
            'delivered_at': null,
            'read_by_member_at': null,
            'task': {'id': 812, 'title': 'Logo'},
            'about_task': null,
            'about_todo': null,
            'file': null,
            'edited_at': null,
          },
        ])
        ..adapter.reply(201, {'id': 502, 'sender': 'member', 'body': 'Done'})
        ..adapter.reply(200, {'marked': 3});
      final chat = MemberChatApi(h.http);
      final lines = await chat.adminLines(before: 600);
      expect(h.adapter.last.path, '/api/member/admin-chat/');
      expect(h.adapter.last.queryParameters, {'before': 600});
      expect(lines.single.body, isNull);
      expect(lines.single.task?['id'], 812);
      final reply = await chat.sendToOwner(body: 'Done', aboutTask: 812);
      expect(h.adapter.last.data, {'body': 'Done', 'about_task': 812});
      expect(reply.sender, 'member');
      expect(await chat.markAdminRead(), 3);
    });

    test('F1, F3, F4, F6, F7 files', () async {
      final h = Harness()
        ..adapter.reply(200, {
          'allowed': true,
          'max_bytes': 104857600,
          'keep_days': 7,
          'send': 'none',
        })
        ..adapter.reply(200, fileJson)
        ..adapter.reply(200, {
          'url': 'https://dev.backend.zinwe.io/relay/file/x?t=1',
          'inline_url':
              'https://dev.backend.zinwe.io/relay/file/x?t=1&inline=1',
          'status_url': 'https://dev.backend.zinwe.io/relay/status/x?t=1',
          'expires_at': '2026-12-10T09:45:00Z',
        })
        ..adapter.reply(200, {...fileJson, 'state': 'stopped'})
        ..adapter.reply(200, [
          {
            ...fileJson,
            'chat': {'kind': 'group', 'id': 12},
          },
        ]);
      final chat = MemberChatApi(h.http);
      expect((await chat.filesInfo()).send, 'none');
      expect((await chat.file(fileJson['id']! as String)).size, 20480);
      final ticket = await chat.fileTicket('x');
      expect(h.adapter.last.path, '/api/member/chat/files/x/ticket/');
      expect(ticket.inlineUrl, endsWith('inline=1'));
      expect((await chat.stopFile('x')).state, 'stopped');
      expect((await chat.sharedFiles()).single.chat?['id'], 12);
      expect(chat.thumbPath('x'), '/api/member/chat/files/x/thumb/');
    });
  });

  group('MemberProfileApi', () {
    test('P1–P3 picture: null, avatar, clear', () async {
      final h = Harness()
        ..adapter.reply(200, {'picture': null})
        ..adapter.reply(200, {
          'picture': {'kind': 'avatar', 'key': 'fox'},
        })
        ..adapter.reply(204);
      final api = MemberProfileApi(h.http);
      expect(await api.picture(), isNull);
      final set = await api.setAvatar('fox');
      expect(h.adapter.last.data, {'kind': 'avatar', 'key': 'fox'});
      expect(set?.key, 'fox');
      await api.clearPicture();
      expect(h.adapter.last.method, 'DELETE');
    });

    test('P4 hours, P5 feedback, P6 issue', () async {
      final h = Harness()
        ..adapter.reply(200, {
          'days': '1111110',
          'start': '09:30',
          'end': '18:30',
          'late_grace_min': 10,
          'break_allowed_min': 60,
          'break_ok_over_min': 10,
          'tell_member_over': true,
          'full_day_hours': 8,
          'working_today': true,
          'holiday_today': null,
          'leave_today': null,
        })
        ..adapter.reply(201, {'id': 4})
        ..adapter.reply(201, {'id': 9});
      final api = MemberProfileApi(h.http);
      final hours = await api.hours();
      expect(hours.days, '1111110');
      expect(hours.fullDayHours, 8);
      expect(await api.sendFeedback(rating: 9), 4);
      expect(h.adapter.last.data, {'rating': 9});
      expect(await api.reportIssue(description: 'Crash', kind: 'bug'), 9);
      expect(h.adapter.last.data, {'description': 'Crash', 'kind': 'bug'});
    });
  });

  group('MemberWorkApi', () {
    test('W1 parses the member-api §4.1 example', () async {
      final h = Harness()
        ..adapter.reply(200, {
          'date': '2026-12-10',
          'server_time': '2026-12-10T11:02:00Z',
          'offline_after_s': 180,
          'pc': {
            'id': 41,
            'name': 'KARAN-PC',
            'online': true,
            'last_seen_at': '2026-12-10T11:01:31Z',
            'update_needed': false,
            'consent': 'given',
          },
          'day': {
            'state': 'working',
            'since': '2026-12-10T09:32:10Z',
            'worked_seconds': 5400,
            'break_seconds': 600,
            'breaks': 1,
            'working_today': true,
            'holiday_today': null,
            'leave_today': null,
          },
          'log': [
            {
              'id': 9031,
              'state': 'on_break',
              'at': '2026-12-10T10:40:00Z',
              'reason': 'Lunch',
              'note': '',
              'approval': 'pending',
              'decision_note': '',
            },
          ],
          'asks': [
            {
              'id': 77,
              'kind': 'break',
              'state': 'applied',
              'at': '2026-12-10T10:39:52Z',
            },
          ],
          'health': [
            {
              'kind': 'update_needed',
              'title': 'Your PC needs the Zinwe update',
            },
          ],
          'alerts': null,
        });
      final today = await MemberWorkApi(h.http).today();
      expect(today.pc?.name, 'KARAN-PC');
      expect(today.day?.workedSeconds, 5400);
      expect(today.log.single.approval, 'pending');
      expect(today.asks.single.state, 'applied');
      expect(today.health.single.kind, 'update_needed');
      expect(today.alerts, isNull);
    });

    test('W1 with no PC and no work hours', () async {
      final h = Harness()
        ..adapter.reply(200, {
          'date': '2026-12-10',
          'pc': null,
          'day': null,
          'log': <Object?>[],
          'health': <Object?>[],
          'alerts': null,
        });
      final today = await MemberWorkApi(h.http).today();
      expect(today.pc, isNull);
      expect(today.day, isNull);
    });

    test('W2 ask, L1 leave, L2 ask leave', () async {
      final h = Harness()
        ..adapter.reply(202, {
          'ask': {'id': 78, 'kind': 'break', 'state': 'pending'},
        })
        ..adapter.reply(200, [
          {
            'id': 3,
            'member_id': 7,
            'member_name': 'Karan',
            'date': '2026-12-12',
            'half': '',
            'status': 'pending',
            'note': '',
            'created_at': '2026-12-10T08:00:00Z',
            'decided_at': null,
          },
        ])
        ..adapter.reply(201, {'id': 4, 'date': '2026-12-13'});
      final api = MemberWorkApi(h.http);
      final ask = await api.ask(kind: 'break', reason: 'Lunch');
      expect(h.adapter.last.data, {'kind': 'break', 'reason': 'Lunch'});
      expect(ask.state, 'pending');
      expect((await api.leave()).single.status, 'pending');
      expect((await api.askLeave(date: '2026-12-13')).id, 4);
    });

    test('W2 409 no_pc_online is a conflict', () async {
      final h = Harness()
        ..adapter.reply(409, {
          'code': 'no_pc_online',
          'detail': 'Your PC is offline.',
        });
      await expectLater(
        MemberWorkApi(h.http).ask(kind: 'logout'),
        throwsA(
          isA<HttpStatusError>()
              .having((e) => e.code, 'code', 'no_pc_online')
              .having((e) => e.problem, 'problem', ApiProblem.conflict),
        ),
      );
    });
  });

  group('PushApi', () {
    const settings = {
      'enabled': true,
      'kinds': {'chat': true, 'task': true, 'approval': true, 'alert': false},
      'quiet': {'mode': 'work_hours', 'start': '20:00', 'end': '08:00'},
      'preview': true,
    };

    test('X1 register sends the core §5.1 body; unregister', () async {
      final h = Harness()
        ..adapter.reply(200, {'id': 3, 'settings': settings})
        ..adapter.reply(204);
      final api = PushApi(h.http);
      final row = await api.register(
        app: 'zinwe',
        installId: 'i-1',
        fcmToken: 'fcm-1',
        appVersion: '1.7.0',
        locale: 'en-IN',
      );
      expect(h.adapter.last.method, 'PUT');
      expect(h.adapter.last.data, {
        'app': 'zinwe',
        'install_id': 'i-1',
        'fcm_token': 'fcm-1',
        'app_version': '1.7.0',
        'locale': 'en-IN',
      });
      expect(row.settings?.quiet.mode, QuietMode.workHours);
      await api.unregister(app: 'zinwe', installId: 'i-1');
      expect(h.adapter.last.data, {'app': 'zinwe', 'install_id': 'i-1'});
    });

    test('X2 settings and a partial patch in snake case', () async {
      final h = Harness()
        ..adapter.reply(200, settings)
        ..adapter.reply(200, {...settings, 'preview': false});
      final api = PushApi(h.http);
      final got = await api.settings();
      expect(got.kinds.alert, isFalse);
      expect(got.toJson()['quiet'], {
        'mode': 'work_hours',
        'start': '20:00',
        'end': '08:00',
      });
      final next = await api.updateSettings(
        preview: false,
        quiet: const QuietHours(mode: QuietMode.custom, start: '21:00'),
      );
      expect(h.adapter.last.data, {
        'quiet': {'mode': 'custom', 'start': '21:00'},
        'preview': false,
      });
      expect(next.preview, isFalse);
    });
  });

  group('LiveApi', () {
    test('ticket and config use the member token', () async {
      final h = Harness()
        ..adapter.reply(200, {'enabled': false, 'reason': 'company_off'})
        ..adapter.reply(200, {'enabled': true, 'transport': 'ws'});
      final api = LiveApi(h.http);
      expect(await api.ticket(), {'enabled': false, 'reason': 'company_off'});
      expect(h.adapter.last.data, {'client': 'android'});
      expect(h.adapter.last.headers['Authorization'], 'Member zm_test');
      expect(await api.config(), {'enabled': true, 'transport': 'ws'});
    });

    test('poll carries the ticket only, with after and wait', () async {
      final h = Harness()
        ..adapter.reply(200, {'events': <Object?>[], 'cursor': '5'});
      await LiveApi(h.http)
          .poll('https://dev.backend.zinwe.io/live/poll', 'tk9', '4');
      final sent = h.adapter.last;
      expect(sent.headers['Authorization'], 'Live tk9');
      expect(sent.queryParameters, {'after': '4', 'wait': 25});
      expect(sent.receiveTimeout, const Duration(seconds: 40));
    });

    // The machine owns backoff (finding a1a #7/#15): a 503 or a dead
    // long-poll reaches it after one request, never three.
    test('poll and config go out once: no client retries', () async {
      final h = Harness()
        ..adapter.reply(503)
        ..adapter.reply(200, {'events': <Object?>[]});
      await expectLater(
        LiveApi(h.http)
            .poll('https://dev.backend.zinwe.io/live/poll', 't', '4'),
        throwsA(
          isA<HttpStatusError>().having((e) => e.statusCode, 'status', 503),
        ),
      );
      expect(h.adapter.requests, hasLength(1));
      expect(h.sleeps, isEmpty);

      final t = Harness()
        ..adapter.fail(DioExceptionType.receiveTimeout)
        ..adapter.reply(200, {'events': <Object?>[]});
      await expectLater(
        LiveApi(t.http)
            .poll('https://dev.backend.zinwe.io/live/poll', 't', '4'),
        throwsA(isA<NetworkError>()),
      );
      expect(t.adapter.requests, hasLength(1));

      final c = Harness()
        ..adapter.reply(502)
        ..adapter.reply(200, {'enabled': true});
      await expectLater(LiveApi(c.http).config(), throwsA(isA<ApiError>()));
      expect(c.adapter.requests, hasLength(1));
    });
  });

  group('core §4 shapes', () {
    test('consent without a configured version still parses', () {
      final c = Consent.fromJson({
        'version': null,
        'accepted_at': null,
        'current_version': null,
        'needs_acceptance': false,
        'notice_url': '/legal/member-notice',
      });
      expect(c.currentVersion, isNull);
      expect(c.needsAcceptance, isFalse);
    });

    test('the member carries picture next to picture_url', () {
      final m = MemberProfile.fromJson({
        'id': 34,
        'name': 'Karan',
        'email': 'karan@acme.in',
        'role': 'design',
        'picture_url': null,
        'picture': {'kind': 'avatar', 'key': 'fox'},
      });
      expect(m.picture?.kind, PictureKind.avatar);
    });
  });
}
