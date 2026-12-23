// MB5b: the outbox (specs/v20.md §6.4): order per chat, client_ref /
// client_id / if_rev, backoff and 429 retry_after, 24-hour give-up, and
// ops that survive an app kill (read first, then send again).
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_core/zinwe_core.dart';

import 'store_fixtures.dart';

void main() {
  group('a1b review', _a1b);
  group('L78(1) chat_client_ref_dedupe', _dedupe);

  var nowMs = DateTime.utc(2026, 12, 22, 6).millisecondsSinceEpoch;
  late LocalStore store;

  setUp(() {
    nowMs = DateTime.utc(2026, 12, 22, 6).millisecondsSinceEpoch;
    store = memoryStore(nowMicros: () => nowMs * 1000);
  });

  Outbox outboxOver(
    GateAdapter adapter, {
    LocalStore? on,
    Future<int?> Function()? self,
  }) {
    final apis = Apis(adapter);
    final outbox = Outbox(
      store: on ?? store,
      chat: apis.chat,
      tasks: apis.tasks,
      selfMemberId: self,
      nowMs: () => nowMs,
      autoRun: false,
    );
    addTearDown(outbox.dispose);
    return outbox;
  }

  Map<String, Object?> bodyOf(RequestOptions o) =>
      (o.data is String ? jsonDecode(o.data as String) : o.data)
          as Map<String, Object?>;

  Future<(int, Object?)> echoLine(RequestOptions o) async {
    final b = bodyOf(o);
    return (
      201,
      lineJson(
        100 + o.hashCode % 1000,
        body: '${b['body']}',
        clientRef: b['client_ref'] as String?,
      ),
    );
  }

  test('a chat line shows at once and goes out with its client_ref', () async {
    final adapter = GateAdapter(echoLine);
    final outbox = outboxOver(adapter);
    final ref = await outbox.sendLine('g7', 'Reached the site', replyTo: 41);
    final pending = await store.pendingLines('g7');
    expect((pending.single.clientRef, pending.single.state), (ref, 'sending'));
    await outbox.run();
    final sent = adapter.sent('POST', '/api/member/chat/7/messages/');
    expect(bodyOf(sent.single), {
      'body': 'Reached the site',
      'reply_to': 41,
      'client_ref': ref,
    });
    expect(await store.pendingLines('g7'), isEmpty);
    expect(await outbox.ops(), isEmpty);
    expect((await store.lines('g7')).single.body, 'Reached the site');
  });

  test('MB11: a line with a file sends file_id or file_ref and the waiting '
      'bubble keeps the file to draw', () async {
    final adapter = GateAdapter(echoLine);
    final outbox = outboxOver(adapter);
    final ref = await outbox.sendLine(
      'g7',
      '',
      fileId: 'f-1',
      fileShown: {'id': 'f-1', 'name': 'site.jpg'},
    );
    await outbox.sendLine('admin', 'From Drive', fileRef: 'f-9');
    final pending = (await store.pendingLines('g7')).single;
    expect(pending.clientRef, ref);
    expect(jsonDecode(pending.fileRef!), {
      'file_id': 'f-1',
      'file': {'id': 'f-1', 'name': 'site.jpg'},
    });
    await outbox.run();
    expect(
      bodyOf(adapter.sent('POST', '/api/member/chat/7/messages/').single),
      {'body': '', 'client_ref': ref, 'file_id': 'f-1'},
    );
    final toOwner = bodyOf(
      adapter.sent('POST', '/api/member/admin-chat/').single,
    );
    expect(toOwner['file_ref'], 'f-9');
    expect(toOwner.containsKey('file_id'), isFalse);
    expect(
      () => outbox.sendLine('g7', '', fileId: 'a', fileRef: 'b'),
      throwsArgumentError,
    );
  });

  test(
    'a1d #20: a Drive ref line whose answer was lost matches only a line '
    'with that file name and size; the name never goes to the server',
    () async {
      for (final (name, size, matches) in [
        ('plan.pdf', 10, true),
        ('other.pdf', 10, false),
        ('plan.pdf', 11, false),
      ]) {
        store = memoryStore(nowMicros: () => nowMs * 1000);
        var down = true;
        final adapter = GateAdapter((o) async {
          if (o.method == 'POST' && down) return (503, {'code': 'down'});
          if (o.method == 'GET') {
            return (
              200,
              [
                {
                  ...lineJson(300, body: '', at: '2026-12-22T06:00:00Z'),
                  'file': {'id': 'copy-1', 'name': name, 'size': size},
                },
              ],
            );
          }
          return echoLine(o);
        });
        final outbox = outboxOver(adapter, self: () async => 4);
        await outbox.sendLine(
          'g7',
          '',
          fileRef: 'f-9',
          fileShown: {'id': 'f-9', 'name': 'plan.pdf', 'size': 10},
        );
        await outbox.run();
        final first = bodyOf(
          adapter.sent('POST', '/api/member/chat/7/messages/').single,
        );
        expect(first.keys.where((k) => k.startsWith('_')), isEmpty);
        expect(first['file_ref'], 'f-9');
        down = false;
        nowMs += 2000;
        await outbox.run();
        expect(
          adapter.sent('POST', '/api/member/chat/7/messages/'),
          hasLength(matches ? 1 : 2),
          reason: '$name $size',
        );
        expect(await outbox.ops(), isEmpty);
      }
    },
  );

  test('lines keep their order inside one chat; another chat is not held '
      'up', () async {
    var down = true;
    final adapter = GateAdapter((o) async {
      if (down && o.path == '/api/member/chat/7/messages/') {
        return (503, {'detail': 'Busy'});
      }
      if (o.method == 'GET') return (200, <Object?>[]);
      return echoLine(o);
    });
    final outbox = outboxOver(adapter);
    await outbox.sendLine('g7', 'one');
    await outbox.sendLine('g7', 'two');
    await outbox.sendLine('g8', 'three');
    await outbox.run();
    List<String> posted() => [
      for (final r in adapter.requests)
        if (r.method == 'POST') '${bodyOf(r)['body']}',
    ];
    expect(posted(), ['one', 'three']);

    down = false;
    nowMs += 2000;
    await outbox.run();
    // "one" was sent and its answer lost (503 may have landed): the thread
    // is read before it goes again.
    expect(adapter.sent('GET', '/api/member/chat/7/messages/'), hasLength(1));
    expect(posted(), ['one', 'three', 'one', 'two']);
    expect(await outbox.ops(), isEmpty);
  });

  test('offline: kept as ready, backoff 2, 4, 8 … 60 s', () async {
    expect(
      [for (var i = 1; i <= 8; i++) Outbox.backoff(i).inSeconds],
      [2, 4, 8, 16, 32, 60, 60, 60],
    );
    final adapter = GateAdapter((o) async => offline(o));
    final outbox = outboxOver(adapter);
    await outbox.sendLine('g7', 'one');
    await outbox.run();
    var op = (await outbox.ops()).single;
    expect((op.state, op.attempts), (OutboxState.ready, 1));
    expect(op.nextTryAt, nowMs + 2000);
    await outbox.run();
    expect(adapter.requests, hasLength(1), reason: 'not due yet');
    nowMs += 2000;
    await outbox.run();
    op = (await outbox.ops()).single;
    expect((op.attempts, op.nextTryAt), (2, nowMs + 4000));
    // It never left the phone: no read before the next try.
    expect(adapter.requests.where((r) => r.method == 'GET'), isEmpty);
  });

  test('429 waits the retry_after the server gave', () async {
    var throttled = true;
    final adapter = GateAdapter((o) async {
      if (throttled) {
        return (429, {'code': 'throttled', 'retry_after': 30});
      }
      return (201, taskJson(5, 1));
    });
    final outbox = outboxOver(adapter);
    await outbox.createTask({'title': 'Call Lumen'});
    await outbox.run();
    final op = (await outbox.ops()).single;
    expect((op.state, op.nextTryAt), (OutboxState.ready, nowMs + 30000));
    throttled = false;
    nowMs += 29000;
    await outbox.run();
    expect(adapter.requests, hasLength(1));
    nowMs += 1000;
    await outbox.run();
    expect(adapter.requests, hasLength(2));
    expect(await outbox.ops(), isEmpty);
    expect((await store.task(5))!.title, 'Task 5');
  });

  test('a task create retries with the same client_id', () async {
    var fail = true;
    final adapter = GateAdapter((o) async {
      if (fail) return (500, {'detail': 'Oops'});
      return (200, taskJson(6, 1));
    });
    final outbox = outboxOver(adapter);
    final clientId = await outbox.createTask({'title': 'Buy tiles'});
    expect(RegExp(r'^[A-Za-z0-9_-]{8,64}$').hasMatch(clientId), isTrue);
    await outbox.run();
    fail = false;
    nowMs += 2000;
    await outbox.run();
    final posts = adapter.sent('POST', '/api/tasks/');
    expect(posts, hasLength(2));
    expect(posts.map((p) => bodyOf(p)['client_id']).toSet(), {clientId});
    expect(await store.task(6), isNotNull);
  });

  test('an edit sends if_rev; 409 conflict keeps the server copy and says '
      '"Changed on another device"', () async {
    final adapter = GateAdapter(
      (o) async => (
        409,
        {
          'code': 'conflict',
          'detail': 'Changed on another device.',
          'task': taskJson(5, 4),
        },
      ),
    );
    final outbox = outboxOver(adapter);
    final notices = <OutboxNotice>[];
    final sub = outbox.notices.listen(notices.add);
    addTearDown(sub.cancel);
    await outbox.editTask(5, {'title': 'Renamed'}, ifRev: 3);
    await outbox.run();
    await pumpEventQueue();
    expect(bodyOf(adapter.requests.single), {'title': 'Renamed', 'if_rev': 3});
    expect(adapter.requests.single.method, 'PATCH');
    expect((await store.task(5))!.rev, 4);
    expect(await outbox.ops(), isEmpty);
    expect(notices.single.message, 'Changed on another device');
    expect(notices.single.taskId, 5);
  });

  test('undo is never queued', () async {
    final outbox = outboxOver(GateAdapter(echoLine));
    expect(() => outbox.taskAction(5, 'undo', heldRev: 3), throwsArgumentError);
    expect(await outbox.ops(), isEmpty);
  });

  test(
    'not sent for 24 hours → failed, "Tap to retry"; a retry sends it',
    () async {
      var up = false;
      final adapter = GateAdapter((o) async {
        if (!up) return offline(o);
        if (o.method == 'GET') return (200, <Object?>[]);
        return echoLine(o);
      });
      final outbox = outboxOver(adapter);
      final notices = <OutboxNotice>[];
      final sub = outbox.notices.listen(notices.add);
      addTearDown(sub.cancel);
      final ref = await outbox.sendLine('g7', 'late');
      await outbox.run();
      nowMs += const Duration(hours: 25).inMilliseconds;
      await outbox.run();
      await pumpEventQueue();
      final op = (await outbox.ops()).single;
      expect(op.state, OutboxState.failed);
      expect((await store.pendingLines('g7')).single.state, 'failed');
      expect(notices.single.message, "Couldn't send. Tap to retry.");
      // Failed ops wait for the person.
      up = true;
      await outbox.run();
      expect(
        adapter.sent('POST', '/api/member/chat/7/messages/'),
        hasLength(1),
      );

      await outbox.retry(op.opId);
      await outbox.run();
      // It went out once before (answer unknown): the thread is read first.
      expect(adapter.sent('GET', '/api/member/chat/7/messages/'), hasLength(1));
      final posts = adapter.sent('POST', '/api/member/chat/7/messages/');
      expect(bodyOf(posts.last)['client_ref'], ref);
      expect(await outbox.ops(), isEmpty);
      expect(await store.pendingLines('g7'), isEmpty);
    },
  );

  test('a1c #10: an Undo on a Done still queued takes it back; nothing '
      'goes out', () async {
    final adapter = GateAdapter((o) async => offline(o));
    final outbox = outboxOver(adapter);
    final op = await outbox.taskAction(5, 'done', heldRev: 3);
    expect(await outbox.cancelUnsent(op), isTrue);
    expect(await outbox.ops(), isEmpty);
    await outbox.run();
    expect(adapter.requests, isEmpty);
    // Offline once (refused before it left): still ours to take back.
    final again = await outbox.taskAction(5, 'done', heldRev: 3);
    await outbox.run();
    expect((await outbox.ops()).single.state, OutboxState.ready);
    expect(await outbox.cancelUnsent(again), isTrue);
    expect(await outbox.ops(), isEmpty);
  });

  test('a1c #10: an op that may be on its way is not taken back', () async {
    final adapter = GateAdapter((o) async => (503, {'code': 'down'}));
    final outbox = outboxOver(adapter);
    final op = await outbox.taskAction(5, 'done', heldRev: 3);
    await outbox.run();
    expect((await outbox.ops()).single.state, OutboxState.unsure);
    expect(await outbox.cancelUnsent(op), isFalse);
    expect(await outbox.ops(), hasLength(1));
    expect(await outbox.cancelUnsent('no-such-op'), isFalse);
  });

  test('a refused task action goes with the server sentence; a refused '
      'line stays as "Tap to retry"', () async {
    final adapter = GateAdapter(
      (o) async => (403, {'code': 'forbidden', 'detail': 'Not your task.'}),
    );
    final outbox = outboxOver(adapter);
    final notices = <OutboxNotice>[];
    final sub = outbox.notices.listen(notices.add);
    addTearDown(sub.cancel);
    await outbox.taskAction(5, 'done', heldRev: 3);
    await outbox.sendLine('g7', 'hello');
    await outbox.run();
    await pumpEventQueue();
    expect(notices.map((n) => n.kind), [
      OutboxNoticeKind.refused,
      OutboxNoticeKind.failed,
    ]);
    expect(notices.first.message, 'Not your task.');
    expect((await outbox.ops()).single.kind, OutboxKind.chatLine);
  });

  test('401 stops the run and keeps the ops (the store is wiped with the '
      'session)', () async {
    final adapter = GateAdapter(
      (o) async => (401, {'code': 'session_revoked'}),
    );
    final outbox = outboxOver(adapter);
    await outbox.sendLine('g7', 'a');
    await outbox.sendLine('g8', 'b');
    await outbox.run();
    expect(adapter.requests, hasLength(1));
    expect(await outbox.ops(), hasLength(2));
  });

  group('kill and restart', () {
    late Directory dir;
    setUp(() {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      dir = Directory.systemTemp.createTempSync('zinwe_outbox_');
    });
    tearDown(() async {
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows may hold the file a moment longer.
      }
    });

    LocalStore open() {
      final db = ZinweDatabase(NativeDatabase(File('${dir.path}/s.db')));
      return LocalStore(db, nowMicros: () => nowMs * 1000);
    }

    /// Runs [queue] on a first app run whose request never answers, kills
    /// the app while it is out, and returns the store of the next run.
    Future<LocalStore> killWhileOut(
      Future<void> Function(Outbox outbox) queue,
    ) async {
      final first = open();
      final gate = Completer<(int, Object?)>();
      final adapter = GateAdapter((o) => gate.future);
      final apis = Apis(adapter);
      final outbox = Outbox(
        store: first,
        chat: apis.chat,
        tasks: apis.tasks,
        nowMs: () => nowMs,
        autoRun: false,
      );
      await queue(outbox);
      final running = outbox.run();
      while (adapter.requests.isEmpty) {
        await pumpEventQueue();
      }
      final op = (await outbox.ops()).single;
      expect(op.state, OutboxState.unsure, reason: 'marked before it went');
      // The kill: the process is gone, the file stays.
      await first.close();
      gate.complete((503, null));
      await running.then((_) {}, onError: (Object _) {});
      final second = open();
      addTearDown(second.close);
      return second;
    }

    test('a chat line that landed is found in the thread and not sent '
        'twice', () async {
      late String ref;
      final store2 = await killWhileOut((o) async {
        ref = await o.sendLine('g7', 'Reached the site');
      });
      expect((await store2.pendingLines('g7')).single.clientRef, ref);
      final adapter = GateAdapter((o) async {
        if (o.method == 'GET') {
          return (
            200,
            [
              lineJson(
                77,
                body: 'Reached the site',
                at: '2026-12-22T06:00:01Z',
              ),
            ],
          );
        }
        return echoLine(o);
      });
      final outbox = outboxOver(adapter, on: store2, self: () async => 4);
      await outbox.run();
      expect(adapter.sent('POST', '/api/member/chat/7/messages/'), isEmpty);
      expect((await store2.line('g7', 77))!.body, 'Reached the site');
      expect(await store2.pendingLines('g7'), isEmpty);
      expect(await outbox.ops(), isEmpty);
    });

    test('a chat line that never landed goes again with the same '
        'client_ref', () async {
      late String ref;
      final store2 = await killWhileOut((o) async {
        ref = await o.sendLine('g7', 'Second try');
      });
      final adapter = GateAdapter((o) async {
        if (o.method == 'GET') return (200, <Object?>[]);
        return echoLine(o);
      });
      final outbox = outboxOver(adapter, on: store2, self: () async => 4);
      await outbox.run();
      final posts = adapter.sent('POST', '/api/member/chat/7/messages/');
      expect(bodyOf(posts.single)['client_ref'], ref);
      expect(await outbox.ops(), isEmpty);
    });

    test('a task action that landed (rev moved, my_undo) is not sent '
        'twice', () async {
      final store2 = await killWhileOut(
        (o) => o.taskAction(5, 'done', heldRev: 3),
      );
      final adapter = GateAdapter(
        (o) async => (
          200,
          taskJson(
            5,
            4,
            status: 'done',
            extra: {
              'my_undo': {
                'activity_id': 9921,
                'action': 'done',
                'until': '2026-12-22T06:05:00Z',
                'seconds_left': 290,
              },
            },
          ),
        ),
      );
      final outbox = outboxOver(adapter, on: store2);
      await outbox.run();
      expect(adapter.sent('POST', '/api/tasks/5/action/'), isEmpty);
      expect(adapter.sent('GET', '/api/tasks/5/'), hasLength(1));
      expect((await store2.task(5))!.status, 'done');
      expect(await outbox.ops(), isEmpty);
    });

    test('a task create goes again with its client_id (a repeat is safe, '
        'L20)', () async {
      late String clientId;
      final store2 = await killWhileOut((o) async {
        clientId = await o.createTask({'title': 'Buy tiles'});
      });
      final adapter = GateAdapter((o) async => (200, taskJson(6, 1)));
      final outbox = outboxOver(adapter, on: store2);
      await outbox.run();
      final post = adapter.sent('POST', '/api/tasks/').single;
      expect(bodyOf(post)['client_id'], clientId);
      expect(await store2.task(6), isNotNull);
    });

    test('a1b #2: the read before a retry fails offline or throttled → the '
        'op stays unsure and is never sent blind', () async {
      final store2 = await killWhileOut(
        (o) => o.taskAction(5, 'done', heldRev: 3),
      );
      var mode = 'offline';
      final adapter = GateAdapter((o) async {
        if (mode == 'offline') return offline(o);
        if (mode == 'throttled') {
          return (429, {'code': 'throttled', 'retry_after': 5});
        }
        return (
          200,
          taskJson(
            5,
            4,
            status: 'review',
            extra: {
              'me': {'member_id': 4},
              'people': [
                {'member_id': 4, 'done_at': '2026-12-22T06:00:01Z'},
              ],
            },
          ),
        );
      });
      final outbox = outboxOver(adapter, on: store2);
      await outbox.run();
      expect((await outbox.ops()).single.state, OutboxState.unsure);
      mode = 'throttled';
      nowMs += 60000;
      await outbox.run();
      final op = (await outbox.ops()).single;
      expect((op.state, op.nextTryAt), (OutboxState.unsure, nowMs + 5000));
      mode = 'online';
      nowMs += 5000;
      await outbox.run();
      expect(adapter.sent('POST', '/api/tasks/5/action/'), isEmpty);
      expect(adapter.sent('GET', '/api/tasks/5/'), hasLength(3));
      expect(await outbox.ops(), isEmpty);
    });

    test('a1b #6: a tick that landed (the step reads done) is not sent '
        'twice', () async {
      final store2 = await killWhileOut(
        (o) => o.taskAction(5, 'tick', extra: {'step_id': 11}, heldRev: 3),
      );
      final adapter = GateAdapter(
        (o) async => (
          200,
          taskJson(
            5,
            4,
            status: 'progress',
            extra: {
              'me': {'member_id': 4},
              'steps': [
                {'id': 11, 'title': 'Tiles', 'done': true},
              ],
            },
          ),
        ),
      );
      final outbox = outboxOver(adapter, on: store2);
      await outbox.run();
      expect(adapter.sent('POST', '/api/tasks/5/action/'), isEmpty);
      expect(await outbox.ops(), isEmpty);
    });

    test('a1b #15: a teammate finishing in the window does not count as '
        'mine: the done goes out', () async {
      final store2 = await killWhileOut(
        (o) => o.taskAction(5, 'done', heldRev: 3),
      );
      final adapter = GateAdapter((o) async {
        if (o.method == 'GET') {
          return (
            200,
            taskJson(
              5,
              4,
              status: 'progress',
              extra: {
                'me': {'member_id': 4},
                'people': [
                  {'member_id': 4, 'done_at': null},
                  {'member_id': 9, 'done_at': '2026-12-22T06:00:01Z'},
                ],
                'activity': [
                  {
                    'by': 'member',
                    'member_id': 9,
                    'action': 'finished',
                    'at': '2026-12-22T06:00:01Z',
                  },
                ],
              },
            ),
          );
        }
        return (200, taskJson(5, 5, status: 'review'));
      });
      final outbox = outboxOver(adapter, on: store2);
      await outbox.run();
      expect(adapter.sent('POST', '/api/tasks/5/action/'), hasLength(1));
      expect(await outbox.ops(), isEmpty);
    });

    test('a1b #16: a retry after 24 hours still finds a line that landed '
        'before it (the window starts at the bubble)', () async {
      final store2 = await killWhileOut((o) => o.sendLine('g7', 'late'));
      final notices = <OutboxNotice>[];
      final down = outboxOver(GateAdapter((o) async => offline(o)), on: store2);
      final sub = down.notices.listen(notices.add);
      addTearDown(sub.cancel);
      nowMs += const Duration(hours: 25).inMilliseconds;
      await down.run();
      await pumpEventQueue();
      final op = (await down.ops()).single;
      expect(op.state, OutboxState.failed);
      await down.retry(op.opId);

      final adapter = GateAdapter((o) async {
        if (o.method == 'GET') {
          return (
            200,
            [lineJson(70, body: 'late', at: '2026-12-22T06:00:01Z')],
          );
        }
        return echoLine(o);
      });
      final outbox = outboxOver(adapter, on: store2, self: () async => 4);
      await outbox.run();
      expect(adapter.sent('POST', '/api/member/chat/7/messages/'), isEmpty);
      expect((await store2.line('g7', 70))!.body, 'late');
      expect(await outbox.ops(), isEmpty);
    });
  });
}

void _a1b() {
  var nowMs = DateTime.utc(2026, 12, 22, 6).millisecondsSinceEpoch;
  late LocalStore store;

  setUp(() {
    nowMs = DateTime.utc(2026, 12, 22, 6).millisecondsSinceEpoch;
    store = memoryStore(nowMicros: () => nowMs * 1000);
  });

  Outbox outboxOver(GateAdapter adapter, {Future<int?> Function()? self}) {
    final apis = Apis(adapter);
    final outbox = Outbox(
      store: store,
      chat: apis.chat,
      tasks: apis.tasks,
      selfMemberId: self,
      nowMs: () => nowMs,
      autoRun: false,
    );
    addTearDown(outbox.dispose);
    return outbox;
  }

  Map<String, Object?> bodyOf(RequestOptions o) =>
      (o.data is String ? jsonDecode(o.data as String) : o.data)
          as Map<String, Object?>;

  const justNow = '2026-12-22T06:00:01Z';

  List<String> trail(GateAdapter a) => [
    for (final r in a.requests) '${r.method} ${r.path}',
  ];

  test('#3: a POST whose connection dropped after it went out is read '
      'before it goes again', () async {
    var posts = 0;
    final adapter = GateAdapter((o) async {
      if (o.method == 'GET') {
        return (
          200,
          taskJson(
            5,
            3,
            extra: {
              'me': {'member_id': 4},
            },
          ),
        );
      }
      if (posts++ == 0) return dropped(o);
      return (200, taskJson(5, 4, status: 'progress'));
    });
    final outbox = outboxOver(adapter);
    await outbox.taskAction(5, 'start', heldRev: 3);
    await outbox.run();
    expect((await outbox.ops()).single.state, OutboxState.unsure);
    nowMs += 2000;
    await outbox.run();
    expect(trail(adapter), [
      'POST /api/tasks/5/action/',
      'GET /api/tasks/5/',
      'POST /api/tasks/5/action/',
    ]);
    expect(await outbox.ops(), isEmpty);
  });

  test('#4 #17: two offline edits of one task: the second carries the rev '
      'the first returned; no "Changed on another device"', () async {
    var held = 3;
    final adapter = GateAdapter((o) async {
      final b = bodyOf(o);
      if (b['if_rev'] != held) {
        return (409, {'code': 'conflict', 'task': taskJson(5, held)});
      }
      held++;
      return (200, taskJson(5, held, extra: {'title': b['title']}));
    });
    final outbox = outboxOver(adapter);
    final notices = <OutboxNotice>[];
    final sub = outbox.notices.listen(notices.add);
    addTearDown(sub.cancel);
    await outbox.editTask(5, {'title': 'A'}, ifRev: 3);
    await outbox.editTask(5, {'title': 'B'}, ifRev: 3);
    await outbox.run();
    await pumpEventQueue();
    expect([for (final r in adapter.requests) bodyOf(r)['if_rev']], [3, 4]);
    expect(notices, isEmpty);
    expect((await store.task(5))!.title, 'B');
    expect(await outbox.ops(), isEmpty);
  });

  test('#4: an edit held back by a 5xx is not overtaken by a later edit of '
      'the same task', () async {
    var held = 3;
    var fail = true;
    final adapter = GateAdapter((o) async {
      if (o.method == 'GET') return (200, taskJson(5, held));
      if (fail) return (503, {'detail': 'Busy'});
      final b = bodyOf(o);
      if (b['if_rev'] != held) return (409, {'code': 'conflict'});
      held++;
      return (200, taskJson(5, held, extra: {'title': b['title']}));
    });
    final outbox = outboxOver(adapter);
    await outbox.editTask(5, {'title': 'A'}, ifRev: 3);
    await outbox.editTask(5, {'title': 'B'}, ifRev: 3);
    await outbox.run();
    expect(adapter.sent('PATCH', '/api/tasks/5/'), hasLength(1));
    fail = false;
    nowMs += 2000;
    await outbox.run();
    expect(
      [
        for (final r in adapter.sent('PATCH', '/api/tasks/5/'))
          '${bodyOf(r)['title']}@${bodyOf(r)['if_rev']}',
      ],
      ['A@3', 'A@3', 'B@4'],
    );
    expect((await store.task(5))!.title, 'B');
  });

  test('#5 #16: an earlier own "ok" is never taken for a lost one', () async {
    var posts = 0;
    final adapter = GateAdapter((o) async {
      if (o.method == 'GET') {
        return (200, [lineJson(100, body: 'ok', at: justNow)]);
      }
      posts++;
      if (posts == 2) return dropped(o);
      return (201, lineJson(posts == 1 ? 100 : 101, body: 'ok', at: justNow));
    });
    final outbox = outboxOver(adapter, self: () async => 4);
    await outbox.sendLine('g7', 'ok');
    await outbox.sendLine('g7', 'ok');
    await outbox.run();
    expect(posts, 2);
    nowMs += 2000;
    await outbox.run();
    expect(posts, 3, reason: 'line 100 answered the first op');
    expect([for (final l in await store.lines('g7')) l.id], [101, 100]);
    expect(await outbox.ops(), isEmpty);
  });

  for (final (name, line, self, sentAgain) in [
    (
      'the server trimmed the text: still found',
      lineJson(77, at: justNow),
      4,
      false,
    ),
    (
      'another op echoed on it: not ours',
      lineJson(77, clientRef: 'someone-else', at: justNow),
      4,
      true,
    ),
    (
      'own id unknown: text alone never counts',
      lineJson(77, at: justNow),
      null,
      true,
    ),
  ]) {
    test('#5 #16: a lost line, $name', () async {
      var posts = 0;
      final adapter = GateAdapter((o) async {
        if (o.method == 'GET') return (200, [line]);
        if (posts++ == 0) return dropped(o);
        return (201, lineJson(78));
      });
      final outbox = outboxOver(adapter, self: () async => self);
      await outbox.sendLine('g7', 'hi\n');
      await outbox.run();
      nowMs += 2000;
      await outbox.run();
      expect(posts, sentAgain ? 2 : 1);
      expect(await outbox.ops(), isEmpty);
    });
  }

  test('#16: a busy chat: the lost line is found on an older page', () async {
    var posts = 0;
    final adapter = GateAdapter((o) async {
      if (o.method == 'GET') {
        final before = o.queryParameters['before'];
        if (before == null) {
          return (
            200,
            [
              for (var id = 200; id < 203; id++)
                lineJson(id, memberId: 9, at: '2026-12-22T06:00:30Z'),
            ],
          );
        }
        expect(before, 200);
        return (200, [lineJson(150, body: 'Reached the site', at: justNow)]);
      }
      posts++;
      return dropped(o);
    });
    final outbox = outboxOver(adapter, self: () async => 4);
    await outbox.sendLine('g7', 'Reached the site');
    await outbox.run();
    nowMs += 2000;
    await outbox.run();
    expect(posts, 1);
    expect(adapter.sent('GET', '/api/member/chat/7/messages/'), hasLength(2));
    expect((await store.line('g7', 150))!.body, 'Reached the site');
    expect(await outbox.ops(), isEmpty);
  });

  group('#6 #15: which activity says an action landed', () {
    final since = DateTime.utc(2026, 12, 22, 5, 58).microsecondsSinceEpoch;
    Map<String, Object?> task({
      List<Map<String, Object?>> activity = const [],
      List<Map<String, Object?>> people = const [],
      List<Map<String, Object?>> steps = const [],
    }) => {
      'id': 5,
      'rev': 4,
      'activity': activity,
      'people': people,
      'steps': steps,
    };
    Map<String, Object?> row(
      String action, {
      int member = 4,
      String note = '',
    }) => {
      'by': 'member',
      'member_id': member,
      'action': action,
      'note': note,
      'at': '2026-12-22T06:00:01Z',
    };
    bool landed(
      Map<String, Object?> t,
      String action, [
      Map<String, Object?> payload = const {},
    ]) => Outbox.actionLanded(
      t,
      action: action,
      payload: payload,
      me: 4,
      since: since,
    );

    test('the backend words: tick → step_done, finish → finished, start → '
        'started, accept → accepted', () {
      expect(landed(task(activity: [row('step_done')]), 'tick'), isTrue);
      expect(landed(task(activity: [row('step_undone')]), 'untick'), isTrue);
      expect(landed(task(activity: [row('finished')]), 'finish'), isTrue);
      expect(landed(task(activity: [row('done')]), 'finish'), isTrue);
      expect(landed(task(activity: [row('started')]), 'start'), isTrue);
      expect(landed(task(activity: [row('accepted')]), 'accept'), isTrue);
      expect(landed(task(activity: [row('tick')]), 'tick'), isFalse);
    });

    test('state wins where there is one: a ticked step, my done_at', () {
      final ticked = task(
        steps: [
          {'id': 11, 'done': true},
        ],
      );
      expect(landed(ticked, 'tick', {'step_id': 11}), isTrue);
      expect(landed(ticked, 'untick', {'step_id': 11}), isFalse);
      final finished = task(
        people: [
          {'member_id': 4, 'done_at': '2026-12-22T06:00:01Z'},
        ],
      );
      expect(landed(finished, 'finish'), isTrue);
    });

    test("a teammate's row, an old row, an undone row or another note never "
        'count', () {
      expect(landed(task(activity: [row('done', member: 9)]), 'done'), isFalse);
      expect(
        landed(
          task(
            activity: [
              {...row('done'), 'at': '2026-12-22T05:00:00Z'},
            ],
          ),
          'done',
        ),
        isFalse,
      );
      expect(
        landed(
          task(
            activity: [
              {...row('done'), 'undone_at': '2026-12-22T06:00:05Z'},
            ],
          ),
          'done',
        ),
        isFalse,
      );
      expect(
        landed(task(activity: [row('note', note: 'Other')]), 'note', {
          'note': 'Mine',
        }),
        isFalse,
      );
      expect(
        landed(task(activity: [row('note', note: 'Mine')]), 'note', {
          'note': 'Mine',
        }),
        isTrue,
      );
    });
  });

  test('#10: a task op not sent for 24 hours goes, with a notice (nothing '
      'is left in the table)', () async {
    final outbox = outboxOver(GateAdapter((o) async => offline(o)));
    final notices = <OutboxNotice>[];
    final sub = outbox.notices.listen(notices.add);
    addTearDown(sub.cancel);
    await outbox.taskAction(5, 'done', heldRev: 3);
    await outbox.run();
    nowMs += const Duration(hours: 25).inMilliseconds;
    await outbox.run();
    await pumpEventQueue();
    expect(await outbox.ops(), isEmpty);
    expect(notices.single.kind, OutboxNoticeKind.failed);
    expect(notices.single.taskId, 5);
    expect(
      notices.single.message,
      "Not sent for a day, so that change wasn't saved.",
    );
  });

  test('#18: signed out during a run: the next op never goes out', () async {
    final gate = Completer<(int, Object?)>();
    final adapter = GateAdapter(
      (o) => o.path == '/api/member/chat/7/messages/'
          ? gate.future
          : Future.value((201, lineJson(300, body: 'b'))),
    );
    final outbox = outboxOver(adapter);
    await outbox.sendLine('g7', 'a');
    await outbox.sendLine('g8', 'b');
    final running = outbox.run();
    while (adapter.requests.isEmpty) {
      await pumpEventQueue();
    }
    final disposing = outbox.dispose();
    gate.complete((201, lineJson(299, body: 'a')));
    await disposing;
    await running;
    expect(trail(adapter), ['POST /api/member/chat/7/messages/']);
  });
}

void _dedupe() {
  var nowMs = DateTime.utc(2026, 12, 22, 6).millisecondsSinceEpoch;
  late LocalStore store;
  var dedupe = true;

  setUp(() {
    nowMs = DateTime.utc(2026, 12, 22, 6).millisecondsSinceEpoch;
    store = memoryStore(nowMicros: () => nowMs * 1000);
    dedupe = true;
  });

  Outbox outboxOver(GateAdapter adapter) {
    final apis = Apis(adapter);
    final outbox = Outbox(
      store: store,
      chat: apis.chat,
      tasks: apis.tasks,
      selfMemberId: () async => 4,
      chatRefDedupe: () => dedupe,
      nowMs: () => nowMs,
      autoRun: false,
    );
    addTearDown(outbox.dispose);
    return outbox;
  }

  Map<String, Object?> bodyOf(RequestOptions o) =>
      (o.data is String ? jsonDecode(o.data as String) : o.data)
          as Map<String, Object?>;

  List<String> trail(GateAdapter a) => [
    for (final r in a.requests) '${r.method} ${r.path}',
  ];

  const thread = '/api/member/chat/7/messages/';

  /// The first POST drops after it went out; GET finds nothing; later
  /// POSTs echo the line (the server de-duplicates the same client_ref).
  GateAdapter dropFirst({int drops = 1}) {
    var posts = 0;
    return GateAdapter((o) async {
      if (o.method == 'GET') return (200, <Object?>[]);
      if (posts++ < drops) return dropped(o);
      final b = bodyOf(o);
      return (
        201,
        lineJson(
          90,
          body: '${b['body']}',
          clientRef: b['client_ref'] as String?,
        ),
      );
    });
  }

  test('a dropped chat line goes again without a read while the server '
      'de-duplicates, with the same client_ref', () async {
    final adapter = dropFirst();
    final outbox = outboxOver(adapter);
    final ref = await outbox.sendLine('g7', 'On my way');
    await outbox.run();
    final op = (await outbox.ops()).single;
    expect(op.state, OutboxState.ready);
    expect(Outbox.droppedAt(op), nowMs);
    nowMs += 2000;
    await outbox.run();
    expect(trail(adapter), ['POST $thread', 'POST $thread']);
    expect(
      [for (final r in adapter.requests) bodyOf(r)['client_ref']],
      [ref, ref],
    );
    expect(await outbox.ops(), isEmpty);
    expect((await store.lines('g7')).single.body, 'On my way');
  });

  test(
    'without the flag a dropped chat line is read first (as before)',
    () async {
      dedupe = false;
      final adapter = dropFirst();
      final outbox = outboxOver(adapter);
      await outbox.sendLine('g7', 'On my way');
      await outbox.run();
      expect((await outbox.ops()).single.state, OutboxState.unsure);
      nowMs += 2000;
      await outbox.run();
      expect(trail(adapter), ['POST $thread', 'GET $thread', 'POST $thread']);
      expect(await outbox.ops(), isEmpty);
    },
  );

  test('the flag gone by the retry: read first', () async {
    final adapter = dropFirst();
    final outbox = outboxOver(adapter);
    await outbox.sendLine('g7', 'On my way');
    await outbox.run();
    dedupe = false;
    nowMs += 2000;
    await outbox.run();
    expect(trail(adapter), ['POST $thread', 'GET $thread', 'POST $thread']);
  });

  test('past the window from the first drop: read first, even after '
      'later failures that never reached the server', () async {
    var step = 0;
    final adapter = GateAdapter((o) async {
      if (o.method == 'GET') return (200, <Object?>[]);
      step++;
      if (step == 1) return dropped(o);
      if (step == 2) return offline(o);
      final b = bodyOf(o);
      return (
        201,
        lineJson(90, body: '${b['body']}', clientRef: '${b['client_ref']}'),
      );
    });
    final outbox = outboxOver(adapter);
    await outbox.sendLine('g7', 'On my way');
    final firstDrop = nowMs;
    await outbox.run();
    nowMs += 5 * 60 * 1000;
    await outbox.run(); // offline: stays ready, keeps the first drop time
    final op = (await outbox.ops()).single;
    expect((op.state, Outbox.droppedAt(op)), (OutboxState.ready, firstDrop));
    nowMs = firstDrop + Outbox.dedupeWindow.inMilliseconds + 1;
    await outbox.run();
    expect(trail(adapter), [
      'POST $thread',
      'POST $thread',
      'GET $thread',
      'POST $thread',
    ]);
    expect(await outbox.ops(), isEmpty);
  });

  test('a second drop inside the window keeps the first drop time', () async {
    final adapter = dropFirst(drops: 2);
    final outbox = outboxOver(adapter);
    await outbox.sendLine('g7', 'On my way');
    final firstDrop = nowMs;
    await outbox.run();
    nowMs += 60 * 1000;
    await outbox.run();
    final op = (await outbox.ops()).single;
    expect((op.state, Outbox.droppedAt(op)), (OutboxState.ready, firstDrop));
    expect(trail(adapter), ['POST $thread', 'POST $thread']);
  });

  test(
    'task ops are not chat lines: a dropped action is still read first',
    () async {
      var posts = 0;
      final adapter = GateAdapter((o) async {
        if (o.method == 'GET') {
          return (
            200,
            taskJson(
              5,
              3,
              extra: {
                'me': {'member_id': 4},
              },
            ),
          );
        }
        if (posts++ == 0) return dropped(o);
        return (200, taskJson(5, 4, status: 'progress'));
      });
      final outbox = outboxOver(adapter);
      await outbox.taskAction(5, 'start', heldRev: 3);
      await outbox.run();
      expect((await outbox.ops()).single.state, OutboxState.unsure);
    },
  );
}
