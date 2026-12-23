// MB5a: the sync engine (specs/v20.md §6.3) over tasks C31–C37 and member
// chat: full load, live events with their cursor, fetch: true reloads,
// changed_since walks, and a reload that survives an app kill.
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_core/zinwe_core.dart';

import '../support/harness.dart';
import 'store_fixtures.dart';

void main() {
  late LocalStore store;
  var nowMs = DateTime.utc(2026, 12, 22, 6).millisecondsSinceEpoch;

  setUp(() {
    nowMs = DateTime.utc(2026, 12, 22, 6).millisecondsSinceEpoch;
    store = memoryStore(nowMicros: () => nowMs * 1000);
  });

  SyncEngine engineOver(
    HttpClientAdapter adapter, {
    List<Object>? errors,
    bool Function()? liveDown,
    void Function()? onBatchFailed,
  }) {
    final apis = Apis(adapter);
    final engine = SyncEngine(
      store: store,
      tasks: apis.tasks,
      chat: apis.chat,
      nowMs: () => nowMs,
      liveDown: liveDown,
      onBatchFailed: onBatchFailed,
      onError: (e, _) => errors?.add(e),
    );
    addTearDown(engine.dispose);
    return engine;
  }

  /// A server with tasks open 1–2 (two pages) and done 3, chat 7, an
  /// admin thread.
  (int, Object?) server(RequestOptions o) {
    final q = o.queryParameters;
    return switch ('${o.method} ${o.path}') {
      'GET /api/tasks/' when q['status'] == 'open' && q['cursor'] == null => (
        200,
        page([taskJson(1, 1)], next: 'p2', serverTime: '2026-12-22T06:00:02Z'),
      ),
      'GET /api/tasks/' when q['status'] == 'open' => (
        200,
        page([taskJson(2, 1)], serverTime: '2026-12-22T06:00:02Z'),
      ),
      'GET /api/tasks/' when q['status'] == 'done' => (
        200,
        page([
          taskJson(3, 4, status: 'done'),
        ], serverTime: '2026-12-22T06:00:01Z'),
      ),
      'GET /api/member/chat/' => (200, [conversationJson(7)]),
      'GET /api/member/admin-chat/' => (
        200,
        [
          {
            'id': 90,
            'sender': 'owner',
            'body': 'Welcome',
            'created_at': '2026-12-21T05:00:00Z',
          },
        ],
      ),
      _ => (404, {'code': 'not_found'}),
    };
  }

  test('fresh → a full load: open and done pages, chats, the admin thread; '
      'tasks no longer listed go; the earlier server_time is kept', () async {
    await store.putTask(taskJson(99, 1));
    final adapter = FnAdapter(server);
    final engine = engineOver(adapter)..onNote(const ReloadNote('fresh'));
    await engine.idle;
    expect([for (final t in await store.tasks()) t.id]..sort(), [1, 2, 3]);
    expect(await store.task(99), isNull);
    expect(
      await store.kvGet(StoreKeys.tasksServerTime('scope=all')),
      '2026-12-22T06:00:01.000Z',
    );
    expect((await store.conversations()).map((c) => c.key), contains('g7'));
    expect((await store.line('admin', 90))!.body, 'Welcome');
    expect(await store.kvGet(StoreKeys.reloadPending), isNull);
    final listCalls = adapter.requests.where((r) => r.path == '/api/tasks/');
    expect(listCalls.map((r) => r.queryParameters['scope']).toSet(), {'all'});
    expect(listCalls.map((r) => r.queryParameters['limit']).toSet(), {300});
  });

  test('a live event and its cursor land together; a repeat of the event '
      'is dropped, even by the next run', () async {
    final adapter = FnAdapter(server);
    final engine = engineOver(adapter)
      ..onNote(
        EventNote(
          event('101', 'task.upsert', {
            'task_id': 5,
            'rev': 2,
            'task': taskJson(5, 2),
          }),
          replay: false,
        ),
      )
      ..onCursor(const StoredCursor(subject: 'm34', cursor: '101'));
    await engine.idle;
    expect((await store.task(5))!.rev, 2);
    expect((await store.readCursor())!.cursor, '101');
    expect(await store.hasSeen('101'), isTrue);

    // The app restarts and the channel replays event 101 with other data.
    final next = engineOver(adapter)
      ..onNote(
        EventNote(
          event('101', 'chat.message.new', {
            'conversation_id': 7,
            'line': lineJson(1),
          }),
          replay: true,
        ),
      );
    await next.idle;
    expect(await store.line('g7', 1), isNull);
  });

  test('older task copies lose (rev), removals keep a tombstone', () async {
    final engine = engineOver(FnAdapter(server))
      ..onNote(
        EventNote(
          event('1', 'task.upsert', {'task_id': 5, 'task': taskJson(5, 3)}),
          replay: false,
        ),
      )
      ..onNote(
        EventNote(
          event('2', 'task.upsert', {'task_id': 5, 'task': taskJson(5, 2)}),
          replay: false,
        ),
      )
      ..onNote(
        EventNote(
          event('3', 'task.removed', {
            'task_id': 5,
            'rev': 4,
            'reason': 'cancelled',
          }),
          replay: false,
        ),
      )
      ..onNote(
        EventNote(
          event('4', 'task.upsert', {'task_id': 5, 'task': taskJson(5, 3)}),
          replay: false,
        ),
      );
    await engine.idle;
    expect(await store.task(5), isNull);
    expect(await store.heldRev(5), 4);
  });

  test('fetch: true reloads the object; a reload that fails is kept and '
      'runs at the next start', () async {
    var online = false;
    final adapter = FnAdapter((o) {
      if (o.path == '/api/tasks/8/') {
        return online ? (200, taskJson(8, 6)) : (503, {'detail': 'Try again.'});
      }
      return server(o);
    });
    final errors = <Object>[];
    final engine = engineOver(adapter, errors: errors)
      ..onNote(
        EventNote(
          event('201', 'task.upsert', {'task_id': 8, 'rev': 6}, fetch: true),
          replay: false,
        ),
      );
    await engine.idle;
    expect(await store.task(8), isNull);
    expect(await store.kvGet(StoreKeys.fetchPending), contains('task:8'));

    online = true;
    await engineOver(adapter).start();
    expect((await store.task(8))!.rev, 6);
    expect(await store.kvGet(StoreKeys.fetchPending), isNull);
  });

  test('a task that is gone (404) on a fetch turns into a tombstone', () async {
    await store.putTask(taskJson(9, 1));
    final engine = engineOver(FnAdapter(server))
      ..onNote(
        EventNote(
          event('202', 'task.upsert', {'task_id': 9, 'rev': 2}, fetch: true),
          replay: false,
        ),
      );
    await engine.idle;
    expect(await store.task(9), isNull);
    expect(await store.heldRev(9), greaterThan(1));
  });

  test('a reload cut short (app killed or offline) runs again at the next '
      'start, then its marker goes', () async {
    var up = false;
    final adapter = FnAdapter(
      (o) =>
          up || o.path != '/api/tasks/' ? server(o) : (500, {'detail': 'down'}),
    );
    final engine = engineOver(adapter, errors: [])
      ..onNote(const ReloadNote('fresh'))
      ..onCursor(const StoredCursor(subject: 'm34', cursor: '300'));
    await engine.idle;
    expect(await store.kvGet(StoreKeys.reloadPending), 'fresh');
    expect((await store.readCursor())!.cursor, '300');
    expect(await store.tasks(), isEmpty);

    up = true;
    await engineOver(adapter).start();
    expect(await store.kvGet(StoreKeys.reloadPending), isNull);
    expect(await store.tasks(), hasLength(3));
  });

  test('resync walks changed_since (status all): changes and tombstones; '
      'the first page server_time is the next since', () async {
    await store.putTask(taskJson(1, 1));
    await store.putTask(taskJson(2, 1));
    await store.kvSet(
      StoreKeys.tasksServerTime('scope=all'),
      '2026-12-21T06:00:00Z',
    );
    final adapter = FnAdapter((o) {
      final q = o.queryParameters;
      if (o.path == '/api/tasks/') {
        expect(q['status'], 'all');
        expect(q['changed_since'], '2026-12-21T06:00:00.000Z');
        return q['cursor'] == null
            ? (200, page([taskJson(1, 2)], next: 'k2'))
            : (
                200,
                page([
                  {
                    'id': 2,
                    'rev': 3,
                    'kind': 'assigned',
                    'removed': true,
                    'reason': 'taken',
                    'updated_at': '2026-12-22T05:00:00Z',
                  },
                ]),
              );
      }
      return server(o);
    });
    await engineOver(adapter).resync();
    expect((await store.task(1))!.rev, 2);
    expect(await store.task(2), isNull);
    expect(await store.heldRev(2), 3);
    expect(
      await store.kvGet(StoreKeys.tasksServerTime('scope=all')),
      '2026-12-22T06:00:00.000Z',
    );
  });

  test('changed_since older than 90 days (400) → a full load', () async {
    await store.kvSet(
      StoreKeys.tasksServerTime('scope=all'),
      '2026-08-01T00:00:00Z',
    );
    final adapter = FnAdapter((o) {
      if (o.path == '/api/tasks/' &&
          o.queryParameters['changed_since'] != null) {
        return (
          400,
          {
            'changed_since': ['Older than 90 days. Load the full list.'],
          },
        );
      }
      return server(o);
    });
    await engineOver(adapter).resync();
    expect(await store.tasks(), hasLength(3));
  });

  test('more than 48 hours away → a changed_since walk at start', () async {
    await store.kvSet(
      StoreKeys.tasksServerTime('scope=all'),
      '2026-12-19T06:00:00Z',
    );
    final adapter = FnAdapter(server);
    await engineOver(adapter).start();
    expect(
      adapter.requests
          .where((r) => r.path == '/api/tasks/')
          .map((r) => r.queryParameters['changed_since']),
      contains('2026-12-19T06:00:00.000Z'),
    );
  });

  test('chat events: the echo of an own line removes its bubble and outbox '
      'op; types the store does not hold go out as hints', () async {
    final adapter = FnAdapter(server);
    final engine = engineOver(adapter);
    final outbox = Outbox(
      store: store,
      chat: Apis(adapter).chat,
      tasks: Apis(adapter).tasks,
      autoRun: false,
    );
    addTearDown(outbox.dispose);
    // The send is refused here, so the bubble stays ("Tap to retry").
    final ref = await outbox.sendLine('g7', 'On my way');
    await outbox.run();
    expect(await store.pendingLines('g7'), hasLength(1));
    final hints = <String>[];
    final sub = engine.hints.listen((h) => hints.add(h.type));
    addTearDown(sub.cancel);
    engine
      ..onNote(
        EventNote(
          event('401', 'chat.message.new', {
            'conversation_id': 7,
            'line': lineJson(55, body: 'On my way', clientRef: ref),
            'client_ref': ref,
          }),
          replay: false,
        ),
      )
      ..onNote(
        EventNote(
          event('402', 'work.changed', {'member_id': 4}),
          replay: false,
        ),
      );
    await engine.idle;
    expect((await store.line('g7', 55))!.body, 'On my way');
    expect(await store.pendingLines('g7'), isEmpty);
    // That line answered this op: a later lost "On my way" never takes it.
    expect(await store.outboxFloor('g7'), 55);
    expect(await outbox.ops(), isEmpty);
    expect(hints, ['work.changed']);
  });

  test('synced → the chat list (unread counts) reloads over REST', () async {
    final adapter = FnAdapter(server);
    final engine = engineOver(adapter)
      ..onNote(const SyncedNote(0, LiveMode.ws));
    await engine.idle;
    expect(calls(adapter), contains('GET /api/member/chat/'));
    expect(await store.kvGet(StoreKeys.chatLoadedAt), '$nowMs');
  });

  group('a1b review', () {
    List<String?> since(FnAdapter a) => [
      for (final r in a.requests)
        if (r.path == '/api/tasks/')
          r.queryParameters['changed_since'] as String?,
    ];

    test('#1 #13: nothing loaded yet → start runs a full load whatever the '
        'channel says (live off: no `fresh` ever comes)', () async {
      final adapter = FnAdapter(server);
      await engineOver(adapter, liveDown: () => true).start();
      expect([for (final t in await store.tasks()) t.id]..sort(), [1, 2, 3]);
      expect(
        await store.kvGet(StoreKeys.tasksServerTime('scope=all')),
        isNotNull,
      );
      expect(await store.kvGet(StoreKeys.reloadPending), isNull);
    });

    test('#1 #13: loaded, live off or on REST fallback → start, foreground '
        'and the channel going off each walk changed_since', () async {
      await store.kvSet(
        StoreKeys.tasksServerTime('scope=all'),
        '2026-12-22T05:00:00Z',
      );
      var down = false;
      final adapter = FnAdapter(server);
      final engine = engineOver(adapter, liveDown: () => down);
      await engine.start();
      expect(since(adapter), isEmpty, reason: 'live on, recent: nothing');
      down = true;
      await engine.start();
      expect(since(adapter), hasLength(1));
      await engine.foreground();
      expect(since(adapter), hasLength(2));
      engine.liveWentDown();
      await engine.idle;
      expect(since(adapter), hasLength(3));
      expect(since(adapter).toSet(), {isNotNull});
    });

    test('#7: a task the outbox writes while a full load walks its pages '
        'is kept (not tombstoned)', () async {
      await store.putTask(taskJson(99, 1));
      final adapter = GateAdapter((o) async {
        if (o.path == '/api/tasks/' &&
            o.queryParameters['status'] == 'open' &&
            o.queryParameters['cursor'] == null) {
          // The outbox's answer lands mid-walk.
          nowMs += 1000;
          await store.putTask(taskJson(50, 1));
        }
        return server(o);
      });
      final engine = engineOver(adapter)..onNote(const ReloadNote('fresh'));
      await engine.idle;
      expect([for (final t in await store.tasks()) t.id]..sort(), [
        1,
        2,
        3,
        50,
      ]);
      expect(await store.task(99), isNull);
    });

    test('#9: REST copies use the stored server offset when the channel has '
        'no clock; the list sorts by its last line, pinned first', () async {
      // The phone runs 10 minutes ahead of the server.
      await store.kvSet(StoreKeys.serverOffsetMs, '-600000');
      final adapter = FnAdapter((o) {
        if (o.path == '/api/member/chat/') {
          return (
            200,
            [
              {
                ...conversationJson(7),
                'last_message_at': '2026-12-22T05:00:00Z',
              },
              {
                ...conversationJson(8),
                'last_message_at': '2026-12-22T05:30:00Z',
              },
              {
                ...conversationJson(9),
                'pinned': true,
                'last_message_at': '2026-12-21T05:00:00Z',
              },
            ],
          );
        }
        return server(o);
      });
      final engine = engineOver(adapter)
        ..onNote(const SyncedNote(0, LiveMode.ws));
      await engine.idle;
      expect((await store.conversations()).map((c) => c.key), [
        'g9',
        'g8',
        'g7',
      ]);
      expect((await store.conversation('g7'))!.heldAt, (nowMs - 600000) * 1000);
      // A removal stamped with server time 5 min ago still wins.
      engine.onNote(
        EventNote(
          event('501', 'chat.conversation.removed', {
            'conversation_id': 7,
          }, at: '2026-12-22T05:55:00Z'),
          replay: false,
        ),
      );
      await engine.idle;
      expect((await store.conversations()).map((c) => c.key), ['g9', 'g8']);
    });

    test('#10: the 48 h gap counts from the last time the store heard from '
        'the server, not from the last REST walk', () async {
      await store.kvSet(
        StoreKeys.tasksServerTime('scope=all'),
        '2026-12-19T06:00:00Z',
      );
      final adapter = FnAdapter(server);
      final engine = engineOver(adapter)
        ..onCursor(const StoredCursor(subject: 'm34', cursor: '700'));
      await engine.idle;
      expect(await store.kvGet(StoreKeys.lastSyncedMs), '$nowMs');
      await engine.start();
      expect(since(adapter), isEmpty);
      nowMs += const Duration(hours: 49).inMilliseconds;
      await engine.start();
      expect(since(adapter), hasLength(1));
    });

    test('#21: a batch that cannot be written: its cursor is not stored, '
        'the channel is told and a resync catches up', () async {
      await store.kvSet(
        StoreKeys.tasksServerTime('scope=all'),
        '2026-12-22T05:00:00Z',
      );
      await store.writeCursor(const StoredCursor(subject: 'm34', cursor: '10'));
      await store.db.customStatement(
        'CREATE TRIGGER no_seen BEFORE INSERT ON seen_events '
        "BEGIN SELECT RAISE(ABORT, 'disk said no'); END",
      );
      var told = 0;
      final errors = <Object>[];
      final adapter = FnAdapter(server);
      final engine =
          engineOver(adapter, errors: errors, onBatchFailed: () => told++)
            ..onNote(
              EventNote(
                event('11', 'task.upsert', {
                  'task_id': 5,
                  'task': taskJson(5, 2),
                }),
                replay: false,
              ),
            )
            ..onCursor(const StoredCursor(subject: 'm34', cursor: '11'));
      await engine.idle;
      expect(told, 1);
      expect(describeStoreError(errors.first), 'SqliteException(1811)');
      expect((await store.readCursor())!.cursor, '10');
      expect(since(adapter), ['2026-12-22T05:00:00.000Z']);
    });
  });

  group('L78', () {
    Future<void> pumpUntil(bool Function() done) async {
      for (var i = 0; i < 500 && !done(); i++) {
        await Future<void>.delayed(Duration.zero);
      }
      expect(done(), isTrue);
    }

    bool firstOpenPage(RequestOptions o) =>
        o.path == '/api/tasks/' &&
        o.queryParameters['status'] == 'open' &&
        o.queryParameters['cursor'] == null;

    /// [server], plus a changed_since walk that finds nothing new.
    Future<(int, Object?)> serve(RequestOptions o) async =>
        o.queryParameters['changed_since'] != null
        ? (200, page([], serverTime: '2026-12-22T06:00:05Z'))
        : server(o);
    int fullLoads(GateAdapter a) => a.requests.where(firstOpenPage).length;
    int walks(GateAdapter a) => a.requests
        .where((r) => r.queryParameters['changed_since'] != null)
        .length;

    test('(3) a channel `fresh` while a full load is queued is dropped: one '
        'load', () async {
      await store.kvSet(
        StoreKeys.tasksServerTime('scope=all'),
        '2026-12-22T05:00:00Z',
      );
      final hold = Completer<void>();
      final adapter = GateAdapter((o) async {
        if (o.queryParameters['changed_since'] != null) await hold.future;
        return serve(o);
      });
      final engine = engineOver(adapter)..onNote(const ReloadNote('resync'));
      await pumpUntil(() => adapter.requests.isNotEmpty);
      // The resync is running; the first `fresh` waits behind it and the
      // second one finds it queued.
      engine
        ..onNote(const ReloadNote('fresh'))
        ..onNote(const ReloadNote('fresh'));
      hold.complete();
      await engine.idle;
      expect(fullLoads(adapter), 1);
      expect(walks(adapter), 1);
    });

    test('(3) a channel `fresh` while a full load is running: a '
        'changed_since walk after it, not a second load', () async {
      final hold = Completer<void>();
      final adapter = GateAdapter((o) async {
        if (firstOpenPage(o)) await hold.future;
        return serve(o);
      });
      final engine = engineOver(adapter)..onNote(const ReloadNote('fresh'));
      await pumpUntil(() => adapter.requests.isNotEmpty);
      engine.onNote(const ReloadNote('fresh'));
      hold.complete();
      await engine.idle;
      expect(fullLoads(adapter), 1);
      final walk = adapter.requests.singleWhere(
        (r) => r.queryParameters['changed_since'] != null,
      );
      // From the load's own server_time.
      expect(walk.queryParameters['changed_since'], '2026-12-22T06:00:01.000Z');
      expect(await store.kvGet(StoreKeys.reloadPending), isNull);
    });

    test('(4) foreground with live off walks changed_since at most once a '
        'minute', () async {
      await store.kvSet(
        StoreKeys.tasksServerTime('scope=all'),
        '2026-12-22T05:00:00Z',
      );
      final adapter = GateAdapter(serve);
      final engine = engineOver(adapter, liveDown: () => true);
      await engine.foreground();
      expect(walks(adapter), 1);
      nowMs += 30 * 1000;
      await engine.foreground();
      expect(walks(adapter), 1, reason: '30 s later: no second walk');
      nowMs += 31 * 1000;
      await engine.foreground();
      expect(walks(adapter), 2, reason: '61 s after the first');
    });
  });

  group('opening a thread walks every newer page (a1c #4)', () {
    List<Map<String, Object?>> range(int from, int to) => [
      for (var i = from; i <= to; i++) lineJson(i),
    ];

    test('a group with 450 new lines: three after pages, no hole', () async {
      await store.putChatLine('g7', lineJson(100));
      final adapter = FnAdapter((o) {
        if (o.path != '/api/member/chat/7/messages/') return (404, null);
        final after = int.parse('${o.queryParameters['after']}');
        expect(o.queryParameters['limit'], 200);
        final last = after + 200 > 550 ? 550 : after + 200;
        return (200, range(after + 1, last));
      });
      final engine = engineOver(adapter);
      await engine.openThreadSync('g7');
      expect(
        [for (final r in adapter.requests) r.queryParameters['after']],
        [100, 300, 500],
      );
      final held = await store.lines('g7', limit: 1000);
      expect(held, hasLength(451));
      expect(held.first.id, 550);
    });

    test('a gap past the cap: the held lines go and the newest page is '
        'loaded, so loadOlder fills down from there', () async {
      await store.putChatLine('g7', lineJson(1));
      final adapter = FnAdapter((o) {
        final q = o.queryParameters;
        if (q['after'] != null) {
          final after = int.parse('${q['after']}');
          return (200, range(after + 1, after + 200));
        }
        return (200, range(9951, 10000));
      });
      final engine = engineOver(adapter);
      await engine.openThreadSync('g7');
      expect(adapter.requests, hasLength(catchUpPages + 1));
      final held = await store.lines('g7', limit: 1000);
      expect(held.map((r) => r.id), [for (var i = 10000; i >= 9951; i--) i]);
    });

    test(
      'admin chat: walks before pages down to the highest id held',
      () async {
        await store.putAdminLine('admin', {
          'id': 10,
          'sender': 'owner',
          'body': 'old',
          'created_at': '2026-12-20T10:00:00Z',
        });
        Map<String, Object?> msg(int id) => {
          'id': id,
          'sender': 'owner',
          'body': 'm$id',
          'created_at': '2026-12-21T10:00:00Z',
        };
        final adapter = FnAdapter((o) {
          final before = o.queryParameters['before'];
          final top = before == null ? 120 : int.parse('$before') - 1;
          return (200, [for (var i = top; i > top - 50 && i > 0; i--) msg(i)]);
        });
        final engine = engineOver(adapter);
        await engine.openThreadSync('admin');
        expect(
          [for (final r in adapter.requests) r.queryParameters['before']],
          [null, 71, 21],
        );
        final held = await store.lines('admin', limit: 1000);
        expect(held.map((r) => r.id), [for (var i = 120; i >= 10; i--) i]);
      },
    );
  });
}
