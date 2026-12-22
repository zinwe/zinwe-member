// MB5a / MB5b: the "as the server sent it" methods the offline store and
// the outbox use. They keep every key (the store saves the JSON), still
// check the shape, and send a ready body unchanged.
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:test/test.dart';
import 'package:zinwe_api/zinwe_api.dart';

import 'support/fake_adapter.dart';

Map<String, Object?> task(int id, int rev) => {
  'id': id,
  'rev': rev,
  'kind': 'personal',
  'title': 'Buy tiles',
  'status': 'todo',
  'a_key_this_build_does_not_know': 1,
};

Map<String, Object?> line(int id) => {
  'id': id,
  'by': {'kind': 'member', 'member_id': 4, 'name': 'Priya'},
  'body': 'hi',
  'at': '2026-12-22T05:00:00Z',
  'client_ref': 'r-1',
};

Object? bodyOf(RequestOptions o) =>
    o.data is String ? jsonDecode(o.data as String) : o.data;

void main() {
  group('TasksApi', () {
    test('a page keeps each task as sent, next to the parsed task', () async {
      final h = Harness()
        ..adapter.reply(200, {
          'results': [
            task(1, 2),
            {
              'id': 2,
              'rev': 5,
              'kind': 'assigned',
              'removed': true,
              'reason': 'cancelled',
              'updated_at': '2026-12-22T05:00:00Z',
            },
            task(3, 1),
          ],
          'next_cursor': null,
          'server_time': '2026-12-22T06:00:00Z',
        });
      final page = await TasksApi(h.http).list(status: 'open');
      expect([for (final t in page.tasks) t.id], [1, 3]);
      expect([for (final j in page.taskJson) j['id']], [1, 3]);
      expect(page.taskJson.first['a_key_this_build_does_not_know'], 1);
      expect(page.removed.single.id, 2);
    });

    test('create / edit / action / say send the ready body', () async {
      final h = Harness()
        ..adapter.reply(201, task(9, 1))
        ..adapter.reply(200, task(9, 2))
        ..adapter.reply(200, task(9, 3))
        ..adapter.reply(201, {
          'id': 70,
          'by': {'kind': 'member', 'member_id': 4},
          'body': 'Done?',
          'at': '2026-12-22T05:00:00Z',
        });
      final api = TasksApi(h.http);
      final created = await api.createJson({
        'title': 'Buy tiles',
        'client_id': 'zpabcdef12',
      });
      expect(created['a_key_this_build_does_not_know'], 1);
      expect(bodyOf(h.adapter.last), {
        'title': 'Buy tiles',
        'client_id': 'zpabcdef12',
      });
      await api.editJson(9, {'title': 'Tiles', 'if_rev': 1});
      expect(
        (h.adapter.last.method, h.adapter.last.path),
        ('PATCH', '/api/tasks/9/'),
      );
      expect(bodyOf(h.adapter.last), {'title': 'Tiles', 'if_rev': 1});
      await api.actionJson(9, {'action': 'done'});
      expect(h.adapter.last.path, '/api/tasks/9/action/');
      final said = await api.sayJson(9, {'body': 'Done?'});
      expect(said['id'], 70);
      expect(h.adapter.last.path, '/api/tasks/9/chat/');
    });

    test('a task answer that is not a task is a bad answer', () async {
      final h = Harness()..adapter.reply(200, {'detail': 'odd'});
      await expectLater(
        TasksApi(h.http).getJson(4),
        throwsA(isA<ResponseFormatError>()),
      );
    });
  });

  group('MemberChatApi', () {
    test('lists, one chat and lines come back as sent', () async {
      final h = Harness()
        ..adapter.reply(200, [
          {'id': 7, 'kind': 'group', 'name': 'Design', 'extra': true},
        ])
        ..adapter.reply(200, {'id': 7, 'kind': 'group', 'name': 'Design'})
        ..adapter.reply(200, [line(1), line(2)])
        ..adapter.reply(200, [
          {
            'id': 90,
            'sender': 'owner',
            'body': 'Hi',
            'created_at': '2026-12-22T05:00:00Z',
            'about_task': 5,
          },
        ]);
      final api = MemberChatApi(h.http);
      expect((await api.conversationsJson()).single['extra'], isTrue);
      expect((await api.conversationJson(7))['name'], 'Design');
      final lines = await api.linesJson(7, after: 0);
      expect(lines.first['client_ref'], 'r-1');
      expect(h.adapter.last.queryParameters, {'after': 0});
      final admin = await api.adminLinesJson(before: 100);
      expect(admin.single['about_task'], 5);
      expect(h.adapter.last.queryParameters, {'before': 100});
    });

    test(
      'send and send-to-owner post the ready body (client_ref kept)',
      () async {
        final h = Harness()
          ..adapter.reply(201, line(3))
          ..adapter.reply(201, {
            'id': 91,
            'sender': 'member',
            'body': 'Ok',
            'created_at': '2026-12-22T05:00:00Z',
            'client_ref': 'r-2',
          });
        final api = MemberChatApi(h.http);
        final sent = await api.sendJson(7, {'body': 'hi', 'client_ref': 'r-1'});
        expect(sent['client_ref'], 'r-1');
        expect(h.adapter.last.path, '/api/member/chat/7/messages/');
        expect(bodyOf(h.adapter.last), {'body': 'hi', 'client_ref': 'r-1'});
        final owner = await api.sendToOwnerJson({
          'body': 'Ok',
          'client_ref': 'r-2',
        });
        expect(owner['client_ref'], 'r-2');
        expect(h.adapter.last.path, '/api/member/admin-chat/');
      },
    );

    test('MB9a: edit, delete and flags come back as sent', () async {
      final h = Harness()
        ..adapter.reply(200, {
          ...line(3),
          'body': 'Reached',
          'edited_at': '2026-12-22T05:01:00Z',
        })
        ..adapter.reply(200, {...line(3), 'body': '', 'deleted': true})
        ..adapter.reply(200, {
          'id': 7,
          'kind': 'group',
          'name': 'Design',
          'muted': true,
          'extra': 1,
        });
      final api = MemberChatApi(h.http);
      final edited = await api.editJson(7, 3, 'Reached');
      expect(edited['edited_at'], '2026-12-22T05:01:00Z');
      expect(
        (h.adapter.last.method, h.adapter.last.path),
        ('PATCH', '/api/member/chat/7/messages/3/'),
      );
      expect(bodyOf(h.adapter.last), {'body': 'Reached'});
      final deleted = await api.deleteLineJson(7, 3);
      expect(deleted['deleted'], isTrue);
      expect(h.adapter.last.method, 'DELETE');
      final flags = await api.setFlagsJson(7, muted: true);
      expect((flags['muted'], flags['extra']), (true, 1));
      expect(
        (h.adapter.last.method, h.adapter.last.path),
        ('PATCH', '/api/member/chat/7/'),
      );
      expect(bodyOf(h.adapter.last), {'muted': true});
    });

    test('a list that is not a list of lines is a bad answer', () async {
      final h = Harness()..adapter.reply(200, {'results': <Object?>[]});
      await expectLater(
        MemberChatApi(h.http).linesJson(7),
        throwsA(isA<ResponseFormatError>()),
      );
    });
  });
}
