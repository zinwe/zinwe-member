// member-api T1–T5 and F5 (finding a1a #13): the task API shapes from
// contracts/tasks.md §5/§7 and the backend serializers
// (`z_devices/serializers_tasks.py` TaskV2Serializer, `removal_json`,
// `task_chat_line`).
import 'package:test/test.dart';
import 'package:zinwe_api/zinwe_api.dart';

import 'support/fake_adapter.dart';

Map<String, Object?> taskJson({int id = 812, int rev = 7}) => {
  'id': id,
  'member_id': 4,
  'member_name': 'Priya Shah',
  'member_picture': {'kind': 'avatar', 'key': 'fox'},
  'title': 'Send the GST invoice to Lumen',
  'note': 'Use the new template.',
  'due_at': '2026-12-12T16:00:00+05:30',
  'priority': 'high',
  'steps': [
    {
      'id': 51,
      'title': 'Draft',
      'done': true,
      'owner_id': null,
      'done_by_id': 4,
      'done_at': '2026-12-10T05:00:00Z',
    },
  ],
  'status': 'review',
  'help_note': '',
  'created_at': '2026-12-09T10:00:00Z',
  'updated_at': '2026-12-10T05:00:00Z',
  'status_changed_at': '2026-12-10T05:00:00Z',
  'status_changed_by': 'member',
  'message_id': 5531,
  'activity': [
    {
      'id': 9921,
      'at': '2026-12-10T05:00:00Z',
      'by': 'member',
      'action': 'done',
      'note': '',
      'member_id': 4,
      'member_name': 'Priya Shah',
      'undo_until': '2026-12-10T05:05:00Z',
      'undone_at': null,
    },
  ],
  'talk_count': 2,
  'member': 4,
  'mode': null,
  'in_order': false,
  'repeat': '',
  'next_on': null,
  'group_id': null,
  'repeat_of_id': null,
  'people': [
    {
      'member_id': 4,
      'name': 'Priya Shah',
      'role': 'Accounts',
      'picture': null,
      'state': 'done',
      'steps_total': 1,
      'steps_done': 1,
      'seen_at': '2026-12-09T10:05:00Z',
      'started_at': null,
      'done_at': '2026-12-10T05:00:00Z',
      'note': '',
    },
  ],
  'cantdo_note': '',
  'reopen_note': '',
  'nudged_at': null,
  'chat': {
    'count': 2,
    'unread': 1,
    'last': {'text': 'Sent!', 'by': 'Priya', 'at': '2026-12-10T05:01:00Z'},
  },
  'rev': rev,
  'my_undo': {
    'activity_id': 9921,
    'action': 'done',
    'until': '2026-12-10T05:05:00Z',
    'seconds_left': 252,
  },
  'kind': 'assigned',
  'visibility': 'team',
  'due': {'date': '2026-12-12', 'time': '16:00'},
  'created_by': 'owner',
  'created_by_member_id': null,
  'created_via': 'dashboard',
  'source': {'kind': 'chat_line', 'id': 5531, 'url': ''},
  'client_id': null,
  'deleted': false,
  'deleted_at': null,
  'attachments': [
    {
      'id': '7f0c0000-0000-4000-8000-000000000001',
      'name': 'invoice-1142.pdf',
      'size': 81234,
      'mime': 'application/pdf',
      'kind': 'document',
      'caption': '',
      'risky': false,
      'batch_id': null,
      'width': null,
      'height': null,
      'duration_s': null,
      'thumb_url': null,
      'sender': {'name': 'Priya Shah', 'first_name': 'Priya'},
      'mine': true,
      'available': true,
      'state': 'ok',
      'created_at': '2026-12-10T04:59:00Z',
      'expires_at': '2027-01-09T04:59:00Z',
      'expired': false,
      'added_by': 'member',
      'by_member_id': 4,
      'added_at': '2026-12-10T05:00:00Z',
    },
  ],
  'me': {
    'member_id': 4,
    'turn': false,
    'can_tick': <int>[],
    'state': 'done',
    'restart': false,
  },
};

void main() {
  group('Task JSON v2 (tasks §5)', () {
    test('every field of a full task parses', () {
      final t = Task.fromJson(taskJson());
      expect((t.id, t.rev, t.kind, t.visibility), (812, 7, 'assigned', 'team'));
      expect((t.due?.date, t.due?.time), ('2026-12-12', '16:00'));
      expect(t.status, 'review');
      expect(t.steps.single.doneById, 4);
      expect(t.people.single.stepsDone, 1);
      expect(t.activity.single.undoUntil, DateTime.utc(2026, 12, 10, 5, 5));
      expect(t.myUndo?.activityId, 9921);
      expect(t.myUndo?.secondsLeft, 252);
      expect(t.chat?.unread, 1);
      expect(t.chat?.last?.by, 'Priya');
      expect(t.me?.state, 'done');
      expect(t.source?.kind, 'chat_line');
      final file = t.attachments.single;
      expect(file.file.name, 'invoice-1142.pdf');
      expect(file.file.state, 'ok');
      expect((file.addedBy, file.byMemberId), ('member', 4));
      expect(t.board, isNull);
      expect(t.memberPicture?.kind, PictureKind.avatar);
    });

    test('a personal task with no due, no undo and only the basics', () {
      final t = Task.fromJson({
        'id': 9,
        'rev': 1,
        'kind': 'personal',
        'visibility': 'private',
        'title': 'Call the bank',
        'due': null,
        'my_undo': null,
        'status': 'todo',
      });
      expect(t.due, isNull);
      expect(t.myUndo, isNull);
      expect(t.people, isEmpty);
      expect(t.attachments, isEmpty);
    });
  });

  group('TasksApi', () {
    test(
      'T1 list: tasks, removal tombstones, cursor and server_time',
      () async {
        final h = Harness()
          ..adapter.reply(200, {
            'results': [
              taskJson(),
              {
                'id': 700,
                'rev': 12,
                'kind': 'assigned',
                'removed': true,
                'reason': 'taken',
                'updated_at': '2026-12-10T06:00:00Z',
              },
            ],
            'next_cursor': 'abc',
            'server_time': '2026-12-10T06:00:00Z',
          });
        final page = await TasksApi(h.http).list(
          status: 'all',
          changedSince: DateTime.utc(2026, 12, 9),
          limit: 100,
        );
        final sent = h.adapter.last;
        expect(sent.path, '/api/tasks/');
        expect(sent.headers['Authorization'], 'Member zm_test');
        expect(sent.queryParameters, {
          'status': 'all',
          'changed_since': '2026-12-09T00:00:00.000Z',
          'limit': 100,
        });
        expect(page.tasks.single.id, 812);
        expect(page.removed.single.id, 700);
        expect(page.removed.single.rev, 12);
        expect(page.removed.single.reason, 'taken');
        expect(page.nextCursor, 'abc');
        expect(page.serverTime, DateTime.utc(2026, 12, 10, 6));
        expect(page.truncated, isFalse);
      },
    );

    test('T1 view=day: board per task and truncated', () async {
      final h = Harness()
        ..adapter.reply(200, {
          'results': [
            {
              ...taskJson(),
              'board': {'lane': 'today', 'rank': 2, 'placed': true},
            },
          ],
          'next_cursor': null,
          'server_time': '2026-12-10T06:00:00Z',
          'truncated': true,
        });
      final page = await TasksApi(h.http).list(view: 'day');
      expect(page.tasks.single.board?.lane, 'today');
      expect(page.tasks.single.board?.placed, isTrue);
      expect(page.nextCursor, isNull);
      expect(page.truncated, isTrue);
    });

    test('T1 without a results list is a bad answer', () async {
      final h = Harness()..adapter.reply(200, {'detail': 'oops'});
      await expectLater(
        TasksApi(h.http).list(),
        throwsA(isA<ResponseFormatError>()),
      );
    });

    test('T2 create sends only the fields given', () async {
      final h = Harness()..adapter.reply(201, taskJson());
      final t = await TasksApi(h.http).create(
        title: 'Call the bank',
        who: {'me': true},
        due: const TaskDue(date: '2026-12-12'),
        clientId: 'c-1',
      );
      expect(t.id, 812);
      expect(h.adapter.last.method, 'POST');
      expect(h.adapter.last.data, {
        'title': 'Call the bank',
        'who': {'me': true},
        'due': {'date': '2026-12-12', 'time': null},
        'client_id': 'c-1',
      });
    });

    test('T3 edit, delete, action with undo, place', () async {
      final h = Harness()
        ..adapter.reply(200, taskJson(rev: 8))
        ..adapter.reply(204)
        ..adapter.reply(200, taskJson(rev: 9))
        ..adapter.reply(200, {
          'task_id': 812,
          'board': {'lane': 'next', 'rank': 1, 'placed': true},
          'updated_at': '2026-12-10T06:00:00Z',
        });
      final api = TasksApi(h.http);
      expect((await api.edit(812, {'title': 'New'}, ifRev: 7)).rev, 8);
      expect(h.adapter.last.method, 'PATCH');
      expect(h.adapter.last.data, {'title': 'New', 'if_rev': 7});
      await api.delete(9);
      expect(h.adapter.last.method, 'DELETE');
      expect(h.adapter.last.path, '/api/tasks/9/');
      expect((await api.action(812, 'undo', undoOf: 9921)).rev, 9);
      expect(h.adapter.last.path, '/api/tasks/812/action/');
      expect(h.adapter.last.data, {'action': 'undo', 'undo_of': 9921});
      final placed = await api.place(812, 'next', afterId: 5);
      expect(h.adapter.last.method, 'PUT');
      expect(h.adapter.last.data, {'lane': 'next', 'after_id': 5});
      expect(placed.board?.lane, 'next');
      expect(placed.updatedAt, DateTime.utc(2026, 12, 10, 6));
      expect(placed.task, isNull);
    });

    test('a 409 undo_locked is a conflict', () async {
      final h = Harness()
        ..adapter.reply(409, {
          'code': 'undo_locked',
          'detail': 'Too late to undo.',
          'task': taskJson(),
        });
      await expectLater(
        TasksApi(h.http).action(812, 'undo', undoOf: 1),
        throwsA(
          isA<HttpStatusError>()
              .having((e) => e.code, 'code', 'undo_locked')
              .having((e) => e.problem, 'problem', ApiProblem.conflict),
        ),
      );
    });

    test('T4 attach is refused for a member before Drive; detach', () async {
      final h = Harness()
        ..adapter.reply(403, {
          'code': 'files_need_pc',
          'detail': 'Add files from your PC.',
        })
        ..adapter.reply(200, taskJson());
      final api = TasksApi(h.http);
      await expectLater(
        api.attach(812, fileId: 'f-1'),
        throwsA(
          isA<HttpStatusError>().having((e) => e.code, 'code', 'files_need_pc'),
        ),
      );
      await api.detach(812, 'f-1');
      expect(h.adapter.last.method, 'DELETE');
      expect(h.adapter.last.path, '/api/tasks/812/attachments/f-1/');
    });

    test('T5 chat lines in the task_chat_line shape; say; read', () async {
      final h = Harness()
        ..adapter.reply(200, [
          {
            'id': 77,
            'by': {'kind': 'owner', 'member_id': null, 'name': 'Asha'},
            'body': 'Any news?',
            'at': '2026-12-10T05:00:00Z',
          },
        ])
        ..adapter.reply(201, {
          'id': 78,
          'by': {'kind': 'member', 'member_id': 4, 'name': 'Priya Shah'},
          'body': 'Sent!',
          'at': '2026-12-10T05:01:00Z',
        })
        ..adapter.reply(200, {'ok': true});
      final api = TasksApi(h.http);
      final lines = await api.chat(812, after: 70);
      expect(h.adapter.last.queryParameters, {'after': 70});
      expect(lines.single.by?.kind, 'owner');
      expect(lines.single.by?.memberId, isNull);
      final line = await api.say(812, 'Sent!');
      expect(h.adapter.last.data, {'body': 'Sent!'});
      expect((line.id, line.by?.memberId), (78, 4));
      await api.markChatRead(812);
      expect(h.adapter.last.path, '/api/tasks/812/chat/read/');
    });
  });

  group('F5 thumbnail', () {
    test('bytes come back as they are; 404 is not found', () async {
      final h = Harness()
        ..adapter.replyBytes(200, [137, 80, 78, 71])
        ..adapter.reply(404);
      final api = MemberChatApi(h.http);
      expect(await api.thumb('f-1'), [137, 80, 78, 71]);
      expect(
        h.adapter.requests.first.path,
        '/api/member/chat/files/f-1/thumb/',
      );
      expect(
        h.adapter.requests.first.headers['Authorization'],
        'Member zm_test',
      );
      await expectLater(
        api.thumb('f-2'),
        throwsA(
          isA<HttpStatusError>().having(
            (e) => e.problem,
            'problem',
            ApiProblem.notFound,
          ),
        ),
      );
    });
  });
}
