// MB9a / MB10a: the repos the shared screens use, over a real (in-memory)
// offline store and outbox and a scripted server.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_core/zinwe_core.dart';
import 'package:zinwe_features/zinwe_features.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

typedef Answer = (int, Object?) Function(RequestOptions o);

/// Answers each request with [answer] and keeps it.
final class ScriptedServer implements HttpClientAdapter {
  ScriptedServer(this.answer);

  Answer answer;
  final List<RequestOptions> requests = [];

  List<RequestOptions> sent(String method, String path) => [
    for (final r in requests)
      if (r.method == method && r.path == path) r,
  ];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final (status, json) = answer(options);
    return ResponseBody.fromString(
      json == null ? '' : jsonEncode(json),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Map<String, Object?> bodyOf(RequestOptions o) =>
    (o.data is String ? jsonDecode(o.data as String) : o.data)
        as Map<String, Object?>;

Map<String, Object?> line(
  int id, {
  String body = 'hi',
  int by = 4,
  String at = '2026-12-22T05:00:00Z',
  List<int> seen = const [],
  String? clientRef,
  String? editedAt,
  bool deleted = false,
}) => {
  'id': id,
  'by': {'kind': 'member', 'member_id': by, 'name': by == 4 ? 'Asha' : 'Ravi'},
  'body': body,
  'reply_to': null,
  'task_id': null,
  'system': false,
  'edited': editedAt != null,
  'edited_at': editedAt,
  'deleted': deleted,
  'at': at,
  'seen_by': [
    for (final m in seen) {'member_id': m, 'name': 'M$m'},
  ],
  'file': null,
  'client_ref': ?clientRef,
};

Map<String, Object?> taskJson(
  int id,
  int rev, {
  String status = 'todo',
  Map<String, Object?>? undo,
}) => {
  'id': id,
  'rev': rev,
  'kind': 'personal',
  'title': 'Task $id',
  'status': status,
  'created_at': '2026-12-20T05:00:00Z',
  'updated_at': '2026-12-22T05:00:00Z',
  'my_undo': ?undo,
};

void main() {
  late LocalStore store;
  late ScriptedServer server;
  late ZinweHttp http;
  late Outbox outbox;

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = ZinweDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    store = LocalStore(db);
    await store.kvSet(StoreKeys.selfId, '4');
    server = ScriptedServer((o) => (500, null));
    http = ZinweHttp(
      baseUrl: Uri.parse('https://dev.backend.zinwe.io'),
      identity: const AppIdentity(
        app: 'zinwe',
        version: '0.1.0',
        build: '1',
        platform: 'android',
      ),
      scheme: AuthScheme.member,
      readToken: () async => 'zm_1',
      retryPolicy: RetryPolicy.none,
      adapter: server,
    );
    addTearDown(http.close);
    outbox = Outbox(
      store: store,
      chat: MemberChatSource(MemberChatApi(http)),
      tasks: TasksApi(http),
      selfMemberId: () async => 4,
      autoRun: false,
    );
    addTearDown(outbox.dispose);
  });

  group('StoreChatRepo', () {
    late StoreChatRepo repo;
    setUp(() {
      repo = StoreChatRepo(
        store: store,
        outbox: outbox,
        api: MemberChatApi(http),
      );
    });

    test('a sent line shows at once with a clock, then as mine once the '
        'server has it; "Seen by N" counts others only (L43)', () async {
      await store.putChatLine('g7', line(1, by: 5, body: 'Morning'));
      await store.putChatLine('g7', line(2, seen: [4, 5, 6], body: 'On it'));
      final views = StreamIterator(repo.watchThread('g7'));
      addTearDown(views.cancel);
      expect(await views.moveNext(), isTrue);
      expect(
        [for (final l in views.current) (l.id, l.mine, l.sender, l.seenBy)],
        [(1, false, 'Ravi', 0), (2, true, 'Asha', 2)],
      );
      expect(views.current.last.state, ZinweLineState.seen);

      server.answer = (o) {
        final b = bodyOf(o);
        return (
          201,
          line(3, body: '${b['body']}', clientRef: '${b['client_ref']}'),
        );
      };
      await repo.send('g7', 'Reached the site');
      List<ChatLineView> now;
      do {
        expect(await views.moveNext(), isTrue);
        now = views.current;
      } while (now.length < 3);
      expect(
        (now.last.pending, now.last.state, now.last.body),
        (true, ZinweLineState.sending, 'Reached the site'),
      );
      await outbox.run();
      do {
        expect(await views.moveNext(), isTrue);
        now = views.current;
      } while (now.last.pending);
      expect(
        (now.last.id, now.last.mine, now.last.state),
        (3, true, ZinweLineState.sent),
      );
      expect(now, hasLength(3));
    });

    test('team chats allow reply, edit and delete; the admin chat none', () {
      expect(
        (
          repo.abilities('g7').reply,
          repo.abilities('g7').edit,
          repo.abilities('g7').delete,
        ),
        (true, true, true),
      );
      final admin = repo.abilities('admin');
      expect((admin.reply, admin.edit, admin.delete), (false, false, false));
    });

    test('an edit and a delete land in the store from the answer, so they '
        'show with live off', () async {
      await store.putChatLine('g7', line(2, body: 'On it'));
      server.answer = (o) => o.method == 'PATCH'
          ? (
              200,
              line(2, body: 'On it, 10 min', editedAt: '2026-12-22T05:02:00Z'),
            )
          : (200, line(2, body: '', deleted: true));
      await repo.edit('g7', 2, 'On it, 10 min');
      expect(
        bodyOf(server.sent('PATCH', '/api/member/chat/7/messages/2/')[0]),
        {'body': 'On it, 10 min'},
      );
      var held = await store.line('g7', 2);
      expect((held!.body, held.editedAt != null), ('On it, 10 min', true));
      await repo.delete('g7', 2);
      expect(
        server.sent('DELETE', '/api/member/chat/7/messages/2/'),
        hasLength(1),
      );
      held = await store.line('g7', 2);
      expect((held!.deleted, held.body), (true, ''));
      await expectLater(
        repo.edit('admin', 9, 'x'),
        throwsA(isA<UnsupportedError>()),
      );
    });

    test('mute and pin are written from the answer', () async {
      await store.putConversation('g7', {
        'id': 7,
        'kind': 'group',
        'name': 'Design',
      }, at: 1);
      server.answer = (o) =>
          (200, {'id': 7, 'kind': 'group', 'name': 'Design', 'muted': true});
      await repo.setMuted('g7', muted: true);
      expect(bodyOf(server.requests.single), {'muted': true});
      final chats = await repo.watchChats().first;
      expect((chats.single.key, chats.single.muted), ('g7', true));
    });

    test('read marks go to the right route; a refused one is quiet', () async {
      server.answer = (o) => o.path.endsWith('admin-chat/read/')
          ? (200, {'marked': 2})
          : (503, null);
      await repo.markRead('admin');
      await repo.markRead('g7');
      expect(
        [for (final r in server.requests) r.path],
        ['/api/member/admin-chat/read/', '/api/member/chat/7/read/'],
      );
    });

    test('a1c #2: a deleted line reads as deleted (no lost text, no broken '
        'stream)', () async {
      await store.putChatLine('g7', line(1, by: 5, body: 'Morning'));
      await store.putChatLine('g7', line(2, body: 'Secret plan'));
      await store.deleteChatLine('g7', 2);
      final views = await repo.watchThread('g7').first;
      expect(
        [for (final l in views) (l.id, l.deleted, l.body)],
        [(1, false, 'Morning'), (2, true, '')],
      );
      expect(views.last.mine, isTrue);
    });

    test('a1c #7: admin chat lines never show "edited"', () async {
      await store.putAdminLine('admin', {
        'id': 7,
        'sender': 'owner',
        'body': 'Please check',
        'created_at': '2026-12-20T10:00:00Z',
        'edited_at': '2026-12-20T10:05:00Z',
      });
      final views = await repo.watchThread('admin').first;
      expect((views.single.body, views.single.edited), ('Please check', false));
    });

    test('a1c #5: a read mark the server took zeroes the held unread at '
        'once (live off); a refused one keeps it', () async {
      await store.putConversation('g7', {
        'id': 7,
        'kind': 'group',
        'name': 'Design',
        'unread': 3,
      }, at: 1);
      server.answer = (o) => (503, null);
      await repo.markRead('g7');
      expect((await repo.watchChats().first).single.unread, 3);
      server.answer = (o) => (200, {'marked': 3});
      await repo.markRead('g7');
      expect((await repo.watchChats().first).single.unread, 0);
    });

    test('a1c #19: the list row knows my last line and whether someone saw '
        'it', () async {
      await store.putConversation('g7', {
        'id': 7,
        'kind': 'group',
        'name': 'Design',
      }, at: 1);
      await store.putChatLine('g7', line(1, by: 5, body: 'Morning'));
      var row = (await repo.watchChats().first).single;
      expect((row.lastMine, row.lastSeen), (false, false));
      await store.putChatLine(
        'g7',
        line(2, body: 'On it', at: '2026-12-22T05:01:00Z', seen: [4]),
      );
      row = (await repo.watchChats().first).single;
      expect((row.lastMine, row.lastSeen), (true, false));
      await store.putChatLine(
        'g7',
        line(2, body: 'On it', at: '2026-12-22T05:01:00Z', seen: [4, 5]),
      );
      row = (await repo.watchChats().first).single;
      expect((row.lastMine, row.lastSeen), (true, true));
    });

    test('MB11: a line with a file shows it; a Drive file sent by '
        'file_ref shows at once and lands as one line', () async {
      Map<String, Object?> fileJson(String id, String name) => {
        'id': id,
        'name': name,
        'size': 2400,
        'kind': 'pdf',
        'mime': 'application/pdf',
        'store': 'drive',
        'drive': {'state': 'ready'},
        'state': 'ready',
        'available': true,
      };
      await store.putChatLine('g7', {
        ...line(1, by: 5, body: ''),
        'file': fileJson('f-1', 'brief.pdf'),
      });
      final views = StreamIterator(repo.watchThread('g7'));
      addTearDown(views.cancel);
      expect(await views.moveNext(), isTrue);
      expect(views.current.single.file?.name, 'brief.pdf');

      final drive = ChatFile.fromJson(fileJson('f-9', 'rate-card.pdf'));
      server.answer = (o) {
        final b = bodyOf(o);
        expect(b['file_ref'], 'f-9');
        expect(b.containsKey('file_id'), isFalse);
        return (
          201,
          {
            ...line(2, body: '${b['body']}', clientRef: '${b['client_ref']}'),
            'file': fileJson('f-9', 'rate-card.pdf'),
          },
        );
      };
      await repo.sendDriveFile('g7', drive, body: 'This one');
      List<ChatLineView> now;
      do {
        expect(await views.moveNext(), isTrue);
        now = views.current;
      } while (now.length < 2);
      expect(
        (now.last.pending, now.last.file?.name, now.last.body),
        (true, 'rate-card.pdf', 'This one'),
      );
      await outbox.run();
      do {
        expect(await views.moveNext(), isTrue);
        now = views.current;
      } while (now.last.pending);
      expect((now.last.id, now.last.file?.id), (2, 'f-9'));
      expect(now, hasLength(2));
      expect(server.sent('POST', '/api/member/chat/7/messages/'), hasLength(1));
    });

    test('a1d #4: the waiting line of an upload (uploadDeliveryProvider) '
        'draws a shared Drive file with Open on, not "isn\'t shared any '
        'more"', () async {
      final c = ProviderContainer.test(
        overrides: [outboxProvider.overrideWithValue(outbox)],
      );
      final ready = ChatFile.fromJson({
        'id': 'f-1',
        'name': 'site.jpg',
        'size': 2400,
        'kind': 'image',
        'mime': 'image/jpeg',
        'store': 'drive',
        'drive': {'state': 'ready'},
        'state': 'ok',
        'available': true,
        'mine': true,
      });
      final job = UploadJob(
        id: 'j1',
        path: '/c/uploads/j1-site.jpg',
        name: 'site.jpg',
        size: 2400,
        target: const FileTarget.group(7),
        createdAt: DateTime.utc(2026, 12, 23),
        convKey: 'g7',
      );
      await c.read(uploadDeliveryProvider)(job, ready);
      final views = StreamIterator(repo.watchThread('g7'));
      addTearDown(views.cancel);
      expect(await views.moveNext(), isTrue);
      final f = views.current.single.file!;
      expect(views.current.single.pending, isTrue);
      expect((f.available, f.onDrive, f.drive?.state), (true, true, 'ready'));
    });

    test('a1d #12: a Drive file sent while replying keeps the reply', () async {
      final drive = ChatFile.fromJson({
        'id': 'f-9',
        'name': 'rate-card.pdf',
        'size': 10,
        'store': 'drive',
        'drive': {'state': 'ready'},
        'available': true,
      });
      server.answer = (o) {
        final b = bodyOf(o);
        expect(b['reply_to'], 41);
        expect(b['file_ref'], 'f-9');
        return (201, line(2, body: '', clientRef: '${b['client_ref']}'));
      };
      await repo.sendDriveFile('g7', drive, replyTo: 41);
      await outbox.run();
      expect(server.sent('POST', '/api/member/chat/7/messages/'), hasLength(1));
    });

    test('a failed line retries by its client_ref', () async {
      final ref = await outbox.sendLine('g7', 'hello');
      await store.setPendingState(ref, 'failed');
      server.answer = (o) => (201, line(9, body: 'hello', clientRef: ref));
      await repo.retry(ref);
      await outbox.run();
      expect(await store.pendingLines('g7'), isEmpty);
      expect((await store.line('g7', 9))?.body, 'hello');
    });
  });

  group('StoreTasksRepo', () {
    late StoreTasksRepo repo;
    setUp(() {
      repo = StoreTasksRepo(store: store, outbox: outbox, api: TasksApi(http));
    });

    test('Done goes through the outbox (the card shows a clock until it '
        'lands); the answer updates the task', () async {
      await store.putTask(taskJson(5, 1));
      final task = (await store.tasks()).single;
      server.answer = (o) => (
        200,
        taskJson(
          5,
          2,
          status: 'done',
          undo: {
            'activity_id': 77,
            'action': 'done',
            'until': '2026-12-22T05:05:00Z',
            'seconds_left': 300,
          },
        ),
      );
      await repo.markDone(task);
      expect(await repo.watchPending().first, {5});
      await outbox.run();
      expect(
        bodyOf(server.sent('POST', '/api/tasks/5/action/').single)['action'],
        'done',
      );
      expect(await repo.watchPending().first, isEmpty);
      final done = (await store.tasks()).single;
      expect((done.status, done.myUndo?.activityId), ('done', 77));
    });

    test('Undo is sent at once with undo_of (never queued, D1); 409 '
        'undo_locked reads as locked', () async {
      await store.putTask(
        taskJson(
          5,
          2,
          status: 'done',
          undo: {
            'activity_id': 77,
            'action': 'done',
            'until': '2026-12-22T05:05:00Z',
            'seconds_left': 300,
          },
        ),
      );
      final task = (await store.tasks()).single;
      server.answer = (o) => (200, taskJson(5, 3));
      expect(await repo.undo(task), UndoOutcome.undone);
      expect(bodyOf(server.requests.single), {'action': 'undo', 'undo_of': 77});
      expect(await outbox.ops(), isEmpty);
      expect((await store.tasks()).single.status, 'todo');

      server.answer = (o) =>
          (409, {'code': 'undo_locked', 'detail': 'Undo time is over.'});
      expect(await repo.undo(task), UndoOutcome.locked);
      server.answer = (o) => (409, {'code': 'undo_conflict'});
      expect(await repo.undo(task), UndoOutcome.conflict);
    });

    test('a1c #10: a Done still queued can be taken back; a1c #18: seen, '
        'help and cantdo are queued with their note', () async {
      await store.putTask(taskJson(5, 3));
      final task = (await repo.watchTasks().first).single;
      final op = await repo.markDone(task);
      expect(await repo.cancelQueued(op), isTrue);
      expect(await outbox.ops(), isEmpty);
      await repo.act(task, 'seen');
      await repo.act(task, 'help', note: ' Stuck on the login ');
      final ops = await outbox.ops();
      expect(
        [for (final o in ops) jsonDecode(o.payloadJson)],
        [
          {'action': 'seen'},
          {'note': 'Stuck on the login', 'action': 'help'},
        ],
      );
      expect(() => repo.act(task, 'approve'), throwsArgumentError);
    });

    test('a new task goes to the outbox with who.me and a client_id', () async {
      server.answer = (o) => (201, taskJson(9, 1));
      await repo.create(const NewTask(title: ' Buy tiles ', high: true));
      await outbox.run();
      final body = bodyOf(server.sent('POST', '/api/tasks/').single);
      expect(body['title'], 'Buy tiles');
      expect(body['who'], {'me': true});
      expect(body['priority'], 'high');
      expect('${body['client_id']}', matches(RegExp(r'^[A-Za-z0-9_-]{8,64}$')));
    });

    test('server time without a live clock uses the stored offset', () async {
      await store.kvSet(StoreKeys.serverOffsetMs, '${3600 * 1000}');
      final r = StoreTasksRepo(
        store: store,
        outbox: outbox,
        api: TasksApi(http),
      );
      await Future<void>.delayed(Duration.zero);
      final gap = r.serverNow().difference(DateTime.now());
      expect(gap.inMinutes, inInclusiveRange(59, 60));
      expect(await r.selfId(), 4);
    });
  });
}
