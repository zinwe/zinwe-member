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
      final adapter = GateAdapter((o) async => up ? echoLine(o) : offline(o));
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
      final posts = adapter.sent('POST', '/api/member/chat/7/messages/');
      expect(bodyOf(posts.last)['client_ref'], ref);
      expect(await outbox.ops(), isEmpty);
      expect(await store.pendingLines('g7'), isEmpty);
    },
  );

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
  });
}
