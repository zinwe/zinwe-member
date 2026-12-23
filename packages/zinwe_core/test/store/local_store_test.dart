// MB5a: the store's "which copy wins" rules (core R2, tasks §8), the keep
// rules (specs/v20.md §6.1) and the one-time move of the live cursor.
import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_core/zinwe_core.dart';

const day = Duration.microsecondsPerDay;

Map<String, Object?> task(int id, int rev, {String status = 'sent'}) => {
  'id': id,
  'rev': rev,
  'kind': 'assigned',
  'title': 'Task $id r$rev',
  'status': status,
  'updated_at': '2026-12-10T05:00:00Z',
};

Map<String, Object?> line(
  int id, {
  String at = '2026-12-20T10:00:00Z',
  String body = 'hi',
  String? editedAt,
}) => {
  'id': id,
  'by': {'kind': 'member', 'member_id': 4, 'name': 'Priya'},
  'body': body,
  'at': at,
  'edited_at': editedAt,
  'deleted': false,
};

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  late ZinweDatabase db;
  late LocalStore store;
  var now = DateTime.utc(2026, 12, 22).microsecondsSinceEpoch;

  setUp(() {
    now = DateTime.utc(2026, 12, 22).microsecondsSinceEpoch;
    db = ZinweDatabase(NativeDatabase.memory());
    store = LocalStore(db, nowMicros: () => now);
  });
  tearDown(() => db.close());

  group('tasks: rev wins (R2)', () {
    test('an older or equal rev is dropped; a newer one replaces', () async {
      expect(await store.putTask(task(1, 5)), isTrue);
      expect(await store.putTask(task(1, 4)), isFalse);
      expect(await store.putTask(task(1, 5)), isFalse);
      expect((await store.task(1))!.title, 'Task 1 r5');
      expect(await store.putTask(task(1, 6)), isTrue);
      expect((await store.task(1))!.rev, 6);
    });

    test('a removal keeps its rev as a tombstone: a late older copy never '
        'brings the task back', () async {
      await store.putTask(task(2, 3));
      expect(await store.removeTask(2, 4, 'cancelled'), isTrue);
      expect(await store.task(2), isNull);
      expect(await store.heldRev(2), 4);
      expect(await store.putTask(task(2, 3)), isFalse);
      expect(await store.tasks(), isEmpty);
      // A newer rev (a reopened task) does.
      expect(await store.putTask(task(2, 5)), isTrue);
      expect((await store.tasks()).single.id, 2);
    });

    test('a personal task with deleted: true becomes a tombstone', () async {
      await store.putTask({...task(3, 1), 'kind': 'personal'});
      await store.putTask({...task(3, 2), 'kind': 'personal', 'deleted': true});
      expect(await store.task(3), isNull);
      expect((await store.taskRow(3))!.tombstone, isTrue);
    });

    test('a full load forgets tasks the server no longer lists', () async {
      await store.putTask(task(1, 1));
      await store.putTask(task(2, 1));
      expect(await store.forgetTasksNotIn({1}), 1);
      expect([for (final t in await store.tasks()) t.id], [1]);
    });

    test('a placement moves only forward by updated_at', () async {
      await store.putTask(task(1, 1));
      expect(
        await store.putPlacement(1, {
          'lane': 'today',
          'rank': 'a',
        }, '2026-12-20T10:00:00Z'),
        isTrue,
      );
      expect(
        await store.putPlacement(1, {
          'lane': 'next',
          'rank': 'b',
        }, '2026-12-20T09:00:00Z'),
        isFalse,
      );
      expect((await store.placement(1))!.board, 'today');
    });
  });

  group('chat lines: envelope at wins (R2)', () {
    test('an older event copy is dropped; a tie goes to the higher event '
        'id', () async {
      const key = 'g3';
      expect(
        await store.putChatLine(
          key,
          line(10, body: 'new'),
          eventAt: 200,
          eventId: 5,
        ),
        isTrue,
      );
      expect(
        await store.putChatLine(
          key,
          line(10, body: 'old'),
          eventAt: 100,
          eventId: 9,
        ),
        isFalse,
      );
      expect(
        await store.putChatLine(
          key,
          line(10, body: 'tie low'),
          eventAt: 200,
          eventId: 4,
        ),
        isFalse,
      );
      expect(
        await store.putChatLine(
          key,
          line(10, body: 'tie high'),
          eventAt: 200,
          eventId: 6,
        ),
        isTrue,
      );
      expect((await store.line(key, 10))!.body, 'tie high');
    });

    test('a REST copy holds max(at, edited_at)', () async {
      const key = 'g3';
      await store.putChatLine(
        key,
        line(11, editedAt: '2026-12-20T11:00:00Z', body: 'edited'),
      );
      final held = (await store.line(key, 11))!;
      expect(held.heldAt, microsOf('2026-12-20T11:00:00Z'));
      // An event from before the edit loses to it.
      expect(
        await store.putChatLine(
          key,
          line(11, body: 'stale'),
          eventAt: microsOf('2026-12-20T10:30:00Z'),
        ),
        isFalse,
      );
    });

    test(
      'a deleted line never comes back, and its text goes at once',
      () async {
        const key = 'g3';
        await store.putChatLine(key, line(12, body: 'secret'), eventAt: 100);
        await store.deleteChatLine(key, 12, at: 50);
        final gone = (await store.line(key, 12))!;
        expect((gone.deleted, gone.body), (true, ''));
        // a1c #2: the row keeps a line JSON a thread can read: id, who,
        // when, deleted; never the old text.
        final kept = jsonDecode(gone.json) as Map<String, Object?>;
        expect(kept['id'], 12);
        expect(kept['deleted'], true);
        expect(kept['at'], isNotNull);
        expect(kept['by'], isA<Map<String, Object?>>());
        expect(gone.json, isNot(contains('secret')));
        // A delete for a line never held still has a readable row.
        await store.deleteChatLine(key, 13, at: 60);
        final bare = jsonDecode((await store.line(key, 13))!.json) as Map;
        expect((bare['id'], bare['deleted']), (13, true));
        expect(
          await store.putChatLine(
            key,
            line(12, body: 'secret'),
            eventAt: 999,
            eventId: 99,
          ),
          isFalse,
        );
      },
    );

    test('admin chat lines read created_at / sender / about_task and are '
        'dropped on delete (C45)', () async {
      await store.putAdminLine('admin', {
        'id': 7,
        'sender': 'owner',
        'body': 'Please check',
        'created_at': '2026-12-20T10:00:00Z',
        'about_task': 812,
      });
      final row = (await store.line('admin', 7))!;
      expect((row.taskId, row.body), (812, 'Please check'));
      await store.dropLine('admin', 7);
      expect(await store.line('admin', 7), isNull);
    });
  });

  test('a Secret card line is kept as its id and title only (§6.1)', () async {
    await store.putChatLine('g3', {
      ...line(30),
      'kind': 'secret',
      'title': 'Wi-Fi',
      'body': 'hunter2',
      'secret': {'value': 'hunter2'},
    });
    final row = (await store.line('g3', 30))!;
    expect(row.body, 'Secret card');
    expect(row.json, isNot(contains('hunter2')));
    expect(row.json, contains('Wi-Fi'));
  });

  group('conversations', () {
    test('removed follows the same at rule, and an older upsert does not '
        'bring it back', () async {
      await store.putConversation('g1', {'id': 1, 'name': 'Design'}, at: 100);
      expect(await store.removeConversation('g1', at: 90), isFalse);
      expect(await store.removeConversation('g1', at: 150), isTrue);
      expect(await store.conversations(), isEmpty);
      expect(
        await store.putConversation('g1', {'id': 1, 'name': 'Old'}, at: 120),
        isFalse,
      );
      expect(
        await store.putConversation('g1', {'id': 1, 'name': 'Back'}, at: 200),
        isTrue,
      );
      expect((await store.conversations()).single.title, 'Back');
    });

    test('a read here zeroes the unread count at once and keeps held_at, '
        'so the next newer load still decides (a1c #5, #20)', () async {
      await store.putConversation('g1', {
        'id': 1,
        'name': 'Design',
        'unread': 4,
      }, at: 100);
      await store.markConversationRead('g1');
      final row = (await store.conversation('g1'))!;
      expect((row.unread, row.heldAt), (0, 100));
      expect(jsonDecode(row.json), containsPair('unread', 0));
      await store.markConversationRead('g9'); // not held: nothing happens
      expect(
        await store.putConversation('g1', {
          'id': 1,
          'name': 'Design',
          'unread': 1,
        }, at: 200),
        isTrue,
      );
      expect((await store.conversation('g1'))!.unread, 1);
    });

    test('clearLines drops one thread only', () async {
      await store.putChatLine('g1', {'id': 1, 'at': '2026-12-20T10:00:00Z'});
      await store.putChatLine('g2', {'id': 2, 'at': '2026-12-20T10:00:00Z'});
      await store.clearLines('g1');
      expect(await store.lines('g1'), isEmpty);
      expect(await store.lines('g2'), hasLength(1));
    });
  });

  group('read marks', () {
    test('read times move forward only', () async {
      expect(await store.markRead('g1', 'm4', 100), isTrue);
      expect(await store.markRead('g1', 'm4', 90), isFalse);
      expect((await store.readMarks('g1')).single.readAt, 100);
    });

    test('admin chat state goes none → delivered → read, never back', () async {
      expect(
        await store.markLineState('admin', 5, 'owner', 'read', 10),
        isTrue,
      );
      expect(
        await store.markLineState('admin', 5, 'owner', 'delivered', 20),
        isFalse,
      );
      expect((await store.readMarks('admin')).single.state, 'read');
    });
  });

  group('seen events (dedupe across runs)', () {
    test('keeps the last 500 ids', () async {
      for (var i = 1; i <= 505; i++) {
        now += 1;
        await store.rememberEvent('$i');
      }
      expect(await store.hasSeen('505'), isTrue);
      expect(await store.hasSeen('6'), isTrue);
      expect(await store.hasSeen('5'), isFalse);
    });
  });

  group('keep rules (§6.1)', () {
    test('lines older than 30 days and tombstones older than 90 days '
        'go', () async {
      final recent = DateTime.fromMicrosecondsSinceEpoch(
        now - day,
        isUtc: true,
      ).toIso8601String();
      final old = DateTime.fromMicrosecondsSinceEpoch(
        now - 31 * day,
        isUtc: true,
      ).toIso8601String();
      await store.putChatLine('g1', line(1, at: recent));
      await store.putChatLine('g2', line(1, at: old));
      now -= 91 * day;
      await store.removeTask(4, 1, 'deleted');
      now += 91 * day;
      await store.removeTask(5, 1, 'deleted');
      await store.prune();
      expect(await store.line('g1', 1), isNotNull);
      expect(await store.line('g2', 1), isNull);
      expect(await store.taskRow(4), isNull);
      expect(await store.taskRow(5), isNotNull);
    });

    test('the newest 200 lines of a chat are kept', () async {
      final recent = DateTime.fromMicrosecondsSinceEpoch(
        now - day,
        isUtc: true,
      ).toIso8601String();
      for (var i = 1; i <= 210; i++) {
        await store.putChatLine('g1', line(i, at: recent));
      }
      await store.putTask(task(1, 1, status: 'done')); // 12 days old
      final old = DateTime.fromMicrosecondsSinceEpoch(
        now - 31 * day,
        isUtc: true,
      ).toIso8601String();
      await store.putTask({...task(2, 1, status: 'done'), 'updated_at': old});
      await store.putTask({...task(3, 1), 'updated_at': old});
      await store.prune();
      final kept = await store.lines('g1', limit: 1000);
      expect(kept.length, 200);
      expect(kept.last.id, 11);
      expect(await store.taskRow(1), isNotNull, reason: 'done 12 days ago');
      expect(await store.taskRow(2), isNull, reason: 'done 31 days ago');
      expect(await store.taskRow(3), isNotNull, reason: 'open tasks stay');
    });
  });

  group('the live cursor moves into the store once (MB4 → MB5a)', () {
    const oldKey = 'zinwe.zinwe.live.cursor';

    test(
      'the old secure-storage cursor is copied and its key deleted',
      () async {
        final old = MemoryKeyValueStore({
          oldKey: '{"subject":"m34","cursor":"10240"}',
        });
        expect(await store.migrateCursorFrom(old, oldKey), isTrue);
        expect(
          await store.readCursor(),
          const StoredCursor(subject: 'm34', cursor: '10240'),
        );
        expect(old.values.containsKey(oldKey), isFalse);
        // Nothing from before the cursor is held: a full load is owed, in
        // the same transaction as the cursor (a1b #12).
        expect(await store.kvGet(StoreKeys.reloadPending), 'fresh');
        // A second start finds nothing to move.
        expect(await store.migrateCursorFrom(old, oldKey), isFalse);
        expect((await store.readCursor())!.cursor, '10240');
      },
    );

    test('a store that already loaded once owes no full load', () async {
      await store.kvSet(
        StoreKeys.tasksServerTime('scope=all'),
        '2026-12-22T05:00:00Z',
      );
      final old = MemoryKeyValueStore({
        oldKey: '{"subject":"m34","cursor":"10240"}',
      });
      expect(await store.migrateCursorFrom(old, oldKey), isTrue);
      expect(await store.kvGet(StoreKeys.reloadPending), isNull);
    });

    test(
      'a cursor already in the store wins; the old key still goes',
      () async {
        await store.writeCursor(
          const StoredCursor(subject: 'm34', cursor: '9'),
        );
        final old = MemoryKeyValueStore({
          oldKey: '{"subject":"m34","cursor":"1"}',
        });
        expect(await store.migrateCursorFrom(old, oldKey), isFalse);
        expect((await store.readCursor())!.cursor, '9');
        expect(old.values, isEmpty);
      },
    );

    test('a broken old value is dropped', () async {
      final old = MemoryKeyValueStore({oldKey: '{broken'});
      expect(await store.migrateCursorFrom(old, oldKey), isFalse);
      expect(await store.readCursor(), isNull);
      expect(old.values, isEmpty);
    });
  });

  test(
    'a1b #14: a failed insert never puts its values in the log line',
    () async {
      await store.kvSet('dup', 'first');
      Object? error;
      try {
        await store.db.customStatement(
          'INSERT INTO kv (key, value) VALUES (?, ?)',
          ['dup', 'Reached the site, gate code 4471'],
        );
      } on Object catch (e) {
        error = e;
      }
      expect(error, isNotNull);
      // What sqlite3 itself prints: the SQL and every parameter.
      expect('$error', contains('gate code 4471'));
      final logged = describeStoreError(error!);
      expect(logged, startsWith('SqliteException('));
      expect(logged, isNot(contains('4471')));
      expect(logged, isNot(contains('INSERT')));
    },
  );

  test('a1b #9: chats sort by their last line, pinned first, not by load '
      'time', () async {
    Map<String, Object?> conv(int id, String last, {bool pinned = false}) => {
      'id': id,
      'kind': 'group',
      'name': 'C$id',
      'pinned': pinned,
      'last': {'id': 1, 'body': 'x', 'at': last},
    };
    for (final (id, last, pinned) in [
      (1, '2026-12-20T05:00:00Z', false),
      (2, '2026-12-22T05:00:00Z', false),
      (3, '2026-12-10T05:00:00Z', true),
      (4, '2026-12-21T05:00:00Z', false),
    ]) {
      await store.putConversation(
        'g$id',
        conv(id, last, pinned: pinned),
        at: 1,
      );
    }
    expect((await store.conversations()).map((c) => c.key), [
      'g3',
      'g2',
      'g4',
      'g1',
    ]);
    expect((await store.watchConversations().first).map((c) => c.key), [
      'g3',
      'g2',
      'g4',
      'g1',
    ]);
  });

  test('drafts: empty text deletes', () async {
    await store.setDraft('g1', 'half a thought');
    expect(await store.draft('g1'), 'half a thought');
    await store.setDraft('g1', '  ');
    expect(await store.draft('g1'), isNull);
  });
}
