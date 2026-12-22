import 'dart:async';
import 'dart:convert';

import 'package:zinwe_api/zinwe_api.dart';

import '../live/machine.dart';
import '../live/types.dart';
import 'chat_source.dart';
import 'local_store.dart';

/// A hint for screens about something the store does not hold
/// (`work.changed`, `feed.changed`, …): refetch that screen.
final class SyncHint {
  const SyncHint(this.type, this.data);

  final String type;
  final Object? data;
}

/// Keeps the offline store in step with the server (specs/v20.md §6.3).
///
/// * First start / `fresh`: full REST load of tasks (open and done, walking
///   `next_cursor`), the conversation list and the admin chat's last page.
/// * Live events: applied with the frame's cursor in the same drift
///   transaction (core §3.8); deduped by id across runs (`seen_events`).
/// * `resync` or more than 48 h away: `changed_since` walk (one
///   `server_time` per walk, stored after the last page), tombstones, then
///   the conversation list and the open thread.
/// * A reload the channel asked for is written down (`reload_pending`) in the
///   same transaction as the cursor that comes with it, so a kill before the
///   reload finishes reloads again at the next start.
///
/// Everything runs one job at a time, in the order the live channel gave.
final class SyncEngine {
  SyncEngine({
    required this.store,
    required this.tasks,
    required this.chat,
    this.taskScope = 'all',
    this.pageLimit = 300,
    int Function()? nowMs,
    this.serverOffsetMs,
    this.onError,
  }) : _nowMs = nowMs ?? _wallMs;

  final LocalStore store;
  final TasksApi tasks;
  final ChatSource chat;

  /// The `scope` this app lists tasks with (members `all`).
  final String taskScope;
  final int pageLimit;
  final int Function() _nowMs;

  /// The live channel's clock: `server_now − local now`, in ms (core §3.8).
  final int? Function()? serverOffsetMs;

  /// Told about a job that failed (never with a token or a body).
  final void Function(Object error, StackTrace stack)? onError;

  static int _wallMs() => DateTime.now().millisecondsSinceEpoch;

  /// Longer than this away: a `changed_since` walk on the next start.
  static const Duration longGap = Duration(hours: 48);

  /// Conversation list older than this is reloaded on foreground (§6.3.6).
  static const Duration staleAfter = Duration(minutes: 5);

  final StreamController<SyncHint> _hints = StreamController.broadcast();
  final List<_Job> _queue = [];
  bool _draining = false;
  Completer<void>? _idle;

  /// The conversation the person has open, reloaded after a resync.
  String? openThread;

  Stream<SyncHint> get hints => _hints.stream;

  String get _filter => 'scope=$taskScope';

  /// Done when every queued job has run.
  Future<void> get idle => _idle?.future ?? Future<void>.value();

  // --- entry points from the live channel ---------------------------------

  /// A live note (events, reloads, synced). Never throws.
  void onNote(LiveNote note) {
    switch (note) {
      case EventNote(:final event):
        _enqueue(_EventJob(event));
      case ReloadNote(:final reason):
        _enqueue(_ReloadJob(reason));
      case SyncedNote():
        _enqueue(const _SyncedJob());
      default:
        break;
    }
  }

  /// The channel moved its cursor. Called right after the [EventNote] it
  /// belongs to, so it joins that event's transaction when the event has
  /// not run yet; else it is written on its own.
  void onCursor(StoredCursor cursor) {
    if (_queue.isNotEmpty) {
      final last = _queue.last;
      if (last is _EventJob && last.cursor == null) {
        last.cursor = cursor;
        return;
      }
    }
    _enqueue(_CursorJob(cursor));
  }

  // --- start, foreground ---------------------------------------------------

  /// At app start (after the store opened): a reload left unfinished, or
  /// more than [longGap] since the last sync, runs now.
  Future<void> start() async {
    final pending = await store.kvGet(StoreKeys.reloadPending);
    if (pending != null) {
      _enqueue(_ReloadJob(pending, resumed: true));
    } else if (await _awayTooLong()) {
      _enqueue(const _ReloadJob('resync'));
    }
    await idle;
    await runPendingFetches();
  }

  /// App foreground or network back (§6.3.6): finish a reload left over,
  /// and reload the conversation list when it is older than 5 minutes.
  Future<void> foreground() async {
    final pending = await store.kvGet(StoreKeys.reloadPending);
    if (pending != null) {
      _enqueue(_ReloadJob(pending, resumed: true));
    } else {
      final loaded = int.tryParse(
        await store.kvGet(StoreKeys.chatLoadedAt) ?? '',
      );
      if (loaded == null || _nowMs() - loaded > staleAfter.inMilliseconds) {
        _enqueue(const _ChatListJob());
      }
    }
    await idle;
    await runPendingFetches();
  }

  Future<bool> _awayTooLong() async {
    final raw = await store.kvGet(StoreKeys.tasksServerTime(_filter));
    final t = microsOf(raw);
    if (t == null) return false;
    final nowMicros = _nowMs() * 1000;
    return nowMicros - t > longGap.inMicroseconds;
  }

  // --- REST loads ----------------------------------------------------------

  /// Full load (§6.3.1): tasks open + done, conversations, admin chat.
  Future<void> fullLoad() async {
    final listed = <int>{};
    DateTime? serverTime;
    for (final status in const ['open', 'done']) {
      String? cursor;
      do {
        final page = await tasks.list(
          scope: taskScope,
          status: status,
          cursor: cursor,
          limit: pageLimit,
        );
        await store.transaction(() async {
          for (final json in page.taskJson) {
            final id = json['id'];
            if (id is num) listed.add(id.toInt());
            await store.putTask(json);
          }
        });
        // The earlier of the two walks' times: nothing between them is
        // missed by the next `changed_since`.
        final t = page.serverTime;
        if (t != null && (serverTime == null || t.isBefore(serverTime))) {
          serverTime = t;
        }
        cursor = page.nextCursor;
      } while (cursor != null);
    }
    await store.transaction(() async {
      await store.forgetTasksNotIn(listed);
      if (serverTime != null) {
        await store.kvSet(
          StoreKeys.tasksServerTime(_filter),
          serverTime.toUtc().toIso8601String(),
        );
      }
    });
    await _loadChatList();
    final admin = chat.adminKey(0);
    await _loadThread(admin);
    await store.prune();
  }

  /// Delta load (§6.3.4) from the stored `server_time`; a full load when
  /// there is none or the server refuses it (older than 90 days, L48b).
  Future<void> resync() async {
    final since = DateTime.tryParse(
      await store.kvGet(StoreKeys.tasksServerTime(_filter)) ?? '',
    );
    if (since == null) return fullLoad();
    DateTime? serverTime;
    String? cursor;
    try {
      do {
        final page = await tasks.list(
          scope: taskScope,
          status: 'all',
          changedSince: since,
          cursor: cursor,
          limit: pageLimit,
        );
        serverTime ??= page.serverTime;
        await store.transaction(() async {
          for (final json in page.taskJson) {
            await store.putTask(json);
          }
          for (final gone in page.removed) {
            await store.removeTask(
              gone.id,
              gone.rev,
              gone.reason,
              kind: gone.kind,
            );
          }
        });
        cursor = page.nextCursor;
      } while (cursor != null);
    } on HttpStatusError catch (e) {
      if (e.statusCode == 400 && e.fieldError('changed_since') != null) {
        await store.kvSet(StoreKeys.tasksServerTime(_filter), null);
        return fullLoad();
      }
      rethrow;
    }
    if (serverTime != null) {
      await store.kvSet(
        StoreKeys.tasksServerTime(_filter),
        serverTime.toUtc().toIso8601String(),
      );
    }
    await _loadChatList();
    final open = openThread;
    if (open != null) await _loadThread(open);
    await store.prune();
  }

  /// Opening a thread (§6.3.5): lines after the highest one held, or the
  /// newest page when nothing is held.
  Future<void> openThreadSync(String key) async {
    openThread = key;
    final after = await store.highestLineId(key);
    final lines = await chat.lines(key, after: after);
    await _putLines(key, lines);
  }

  /// An older page of [key] (`before` the lowest id held).
  Future<int> loadOlder(String key) async {
    final before = await store.lowestLineId(key);
    final lines = await chat.lines(key, before: before);
    await _putLines(key, lines);
    return lines.length;
  }

  Future<void> _loadThread(String key) async {
    final lines = await chat.lines(key);
    await _putLines(key, lines);
  }

  Future<void> _putLines(String key, List<Map<String, Object?>> lines) =>
      store.transaction(() async {
        for (final line in lines) {
          if (chat.isAdmin(key)) {
            await store.putAdminLine(key, line);
          } else {
            await store.putChatLine(key, line);
          }
        }
      });

  Future<void> _loadChatList() async {
    final list = await chat.conversations();
    final at = _serverNowMicros();
    await store.transaction(() async {
      for (final entry in list.entries) {
        await store.putConversation(entry.key, entry.value, at: at);
      }
      await store.deactivateConversationsNotIn(
        list.keys.toSet(),
        at: at,
        keep: {chat.adminKey(0)},
      );
      await store.kvSet(StoreKeys.chatLoadedAt, '${_nowMs()}');
    });
  }

  int _serverNowMicros() => (_nowMs() + (serverOffsetMs?.call() ?? 0)) * 1000;

  // --- the job queue -------------------------------------------------------

  void _enqueue(_Job job) {
    _queue.add(job);
    if (!_draining) {
      _draining = true;
      _idle = Completer<void>();
      // After a microtask: the cursor that belongs to an event arrives in
      // the same synchronous effect run and must join it first.
      scheduleMicrotask(() => unawaited(_drain()));
    }
  }

  Future<void> _drain() async {
    try {
      while (_queue.isNotEmpty) {
        final batch = List<_Job>.of(_queue);
        _queue.clear();
        try {
          await _runBatch(batch);
        } on Object catch (e, st) {
          onError?.call(e, st);
        }
        await Future<void>.delayed(Duration.zero);
      }
    } finally {
      _draining = false;
      final idle = _idle;
      _idle = null;
      idle?.complete();
    }
  }

  Future<void> _runBatch(List<_Job> batch) async {
    final reload = batch.whereType<_ReloadJob>().lastOrNull;
    final follow = <String>[];
    // 1. Events, cursors and the reload marker in one transaction.
    await store.transaction(() async {
      if (reload != null && !reload.resumed) {
        await store.kvSet(StoreKeys.reloadPending, reload.reason);
      }
      for (final job in batch) {
        switch (job) {
          case _EventJob(:final event, :final cursor):
            if (!await store.hasSeen(event.id)) {
              await _apply(event, follow);
              await store.rememberEvent(event.id);
            }
            if (cursor != null) await store.writeCursor(cursor);
          case _CursorJob(:final cursor):
            await store.writeCursor(cursor);
          default:
            break;
        }
      }
      if (follow.isNotEmpty) {
        final held = await _pendingFetches();
        await _savePendingFetches({...held, ...follow}.toList());
      }
      final offset = serverOffsetMs?.call();
      if (offset != null) {
        await store.kvSet(StoreKeys.serverOffsetMs, '$offset');
      }
    });
    // 2. Reloads the events asked for (`fetch: true`), outside the
    //    transaction: they are network calls and R2-checked when they land.
    //    Written down first, so a kill here runs them at the next start.
    if (follow.isNotEmpty) await runPendingFetches();
    // 3. The reload, then the marker goes.
    if (reload != null) {
      if (reload.reason == 'fresh') {
        await fullLoad();
      } else {
        await resync();
      }
      await store.kvSet(StoreKeys.reloadPending, null);
    }
    // 4. After `synced`: unread counts over REST (core §3.8).
    if (batch.any((j) => j is _SyncedJob || j is _ChatListJob) &&
        reload == null) {
      await _loadChatList();
    }
  }

  // --- event rules (core §3.7, §3.8; tasks §8) -----------------------------

  Future<void> _apply(LiveEvent ev, List<String> follow) async {
    final data = ev.data is Map<String, Object?>
        ? ev.data! as Map<String, Object?>
        : const <String, Object?>{};
    final at = microsOf(ev.at) ?? store.nowMicros;
    final eventId = int.tryParse(ev.id) ?? 0;
    int? id(String key) =>
        data[key] is num ? (data[key]! as num).toInt() : null;
    Map<String, Object?>? obj(String key) => data[key] is Map<String, Object?>
        ? data[key]! as Map<String, Object?>
        : null;

    switch (ev.type) {
      case 'task.upsert':
        final taskId = id('task_id');
        final task = obj('task');
        if (ev.fetch || task == null) {
          final rev = id('rev') ?? 0;
          if (taskId == null) return;
          final held = await store.heldRev(taskId);
          if (held == null || rev > held) {
            follow.add('task:$taskId');
          }
        } else {
          await store.putTask(task);
        }
      case 'task.removed':
        final taskId = id('task_id');
        if (taskId == null) return;
        await store.removeTask(
          taskId,
          id('rev') ?? 0,
          '${data['reason'] ?? 'deleted'}',
        );
      case 'task.placed':
        final taskId = id('task_id');
        final board = obj('board');
        if (taskId == null || board == null) return;
        await store.putPlacement(taskId, board, data['updated_at']);
      case 'task.chat.message.new':
        final taskId = id('task_id');
        final line = obj('line');
        if (taskId == null) return;
        if (ev.fetch || line == null) {
          follow.add('tlines:$taskId');
        } else {
          await store.putTaskLine(taskId, line);
        }
      case 'task.chat.read':
        final taskId = id('task_id');
        final readAt = microsOf(data['read_at']);
        if (taskId == null || readAt == null) return;
        await store.markRead('t$taskId', _reader(data['reader']), readAt);
      case 'chat.message.new':
      case 'chat.message.edited':
        final convId = id('conversation_id');
        if (convId == null) return;
        final key = 'g$convId';
        final line = obj('line');
        if (ev.fetch || line == null) {
          follow.add(ev.type.endsWith('new') ? 'lines:$key' : 'thread:$key');
        } else {
          await store.putChatLine(key, line, eventAt: at, eventId: eventId);
        }
        await _confirmRef(data['client_ref']);
      case 'chat.message.deleted':
        final convId = id('conversation_id');
        final lineId = id('line_id');
        if (convId == null || lineId == null) return;
        await store.deleteChatLine('g$convId', lineId, at: at);
      case 'chat.read':
        final convId = id('conversation_id');
        final readAt = microsOf(data['read_at']);
        if (convId == null || readAt == null) return;
        await store.markRead('g$convId', _reader(data['reader']), readAt);
      case 'chat.conversation.upsert':
        final conv = obj('conversation');
        final convId = conv == null ? id('conversation_id') : _idOf(conv);
        if (convId == null) return;
        final key = 'g$convId';
        if (ev.fetch || conv == null) {
          follow.add('conv:$key');
        } else {
          await store.putConversation(key, conv, at: at, eventId: eventId);
        }
      case 'chat.conversation.removed':
        final convId = id('conversation_id');
        if (convId == null) return;
        await store.removeConversation('g$convId', at: at, eventId: eventId);
      case 'chat.settings':
        await _putChatSettings(data, at, eventId);
      case 'admin_chat.message.new':
      case 'admin_chat.message.updated':
        final memberId = id('member_id') ?? 0;
        final key = chat.adminKey(memberId);
        final message = obj('message');
        if (ev.fetch || message == null) {
          follow.add('thread:$key');
        } else {
          await store.putAdminLine(key, message, eventAt: at, eventId: eventId);
        }
        await _confirmRef(data['client_ref']);
      case 'admin_chat.message.deleted':
        final memberId = id('member_id') ?? 0;
        final messageId = id('message_id');
        if (messageId == null) return;
        await store.dropLine(chat.adminKey(memberId), messageId);
      case 'admin_chat.read':
        final memberId = id('member_id') ?? 0;
        final ids = data['ids'];
        final markAt = microsOf(data['at']) ?? at;
        if (ids is! List<Object?>) return;
        for (final lineId in ids) {
          if (lineId is! num) continue;
          await store.markLineState(
            chat.adminKey(memberId),
            lineId.toInt(),
            '${data['side'] ?? ''}',
            '${data['state'] ?? ''}',
            markAt,
          );
        }
      default:
        if (!_hints.isClosed) _hints.add(SyncHint(ev.type, ev.data));
    }
  }

  static int? _idOf(Map<String, Object?> json) =>
      json['id'] is num ? (json['id']! as num).toInt() : null;

  /// `owner` or `m<id>` (read marks keep one row per reader).
  static String _reader(Object? reader) {
    final r = reader is Map<String, Object?>
        ? reader
        : const <String, Object?>{};
    final member = r['member_id'];
    return member is num ? 'm${member.toInt()}' : '${r['kind'] ?? 'owner'}';
  }

  Future<void> _putChatSettings(
    Map<String, Object?> data,
    int at,
    int eventId,
  ) async {
    final raw = await store.kvGet(StoreKeys.chatSettingsJson);
    if (raw != null) {
      try {
        final held = jsonDecode(raw);
        if (held is Map) {
          final heldAt = held['_at'];
          final heldId = held['_id'];
          if (heldAt is num &&
              (heldAt > at ||
                  (heldAt == at && heldId is num && heldId > eventId))) {
            return;
          }
        }
      } on FormatException {
        // Replace a broken value.
      }
    }
    await store.kvSet(
      StoreKeys.chatSettingsJson,
      jsonEncode({...data, '_at': at, '_id': eventId}),
    );
  }

  /// The echo of an optimistic bubble: the line is on the server, so the
  /// bubble and its outbox op go.
  Future<void> _confirmRef(Object? clientRef) async {
    if (clientRef is! String || clientRef.isEmpty) return;
    await store.removePendingLine(clientRef);
    await store.db.customStatement(
      "DELETE FROM outbox WHERE kind IN ('chat_line', 'admin_line') AND "
      'idempotency = ?',
      [clientRef],
    );
  }

  Future<void> _fetchTask(int taskId) async {
    try {
      final json = await tasks.getJson(taskId);
      await store.putTask(json);
    } on HttpStatusError catch (e) {
      if (e.statusCode == 404) {
        final held = await store.heldRev(taskId) ?? 0;
        await store.removeTask(taskId, held + 1, 'gone');
      } else {
        rethrow;
      }
    }
  }

  Future<void> _fetchTaskLines(int taskId) async {
    final held = await store.taskLines(taskId);
    final after = held.isEmpty ? null : held.last.id;
    final lines = await tasks.chat(taskId, after: after);
    await store.transaction(() async {
      for (final l in lines) {
        await store.putTaskLine(taskId, {
          'id': l.id,
          'by': l.by == null
              ? null
              : {
                  'kind': l.by!.kind,
                  'member_id': l.by!.memberId,
                  'name': l.by!.name,
                },
          'body': l.body,
          'at': l.at?.toUtc().toIso8601String(),
        });
      }
    });
  }

  Future<void> _fetchNewLines(String key) async {
    final after = await store.highestLineId(key);
    await _putLines(key, await chat.lines(key, after: after));
  }

  // --- reloads written down (`fetch: true`, R5) ----------------------------

  Future<List<String>> _pendingFetches() async {
    final raw = await store.kvGet(StoreKeys.fetchPending);
    if (raw == null) return const [];
    try {
      final v = jsonDecode(raw);
      return v is List ? [for (final x in v) '$x'] : const [];
    } on FormatException {
      return const [];
    }
  }

  Future<void> _savePendingFetches(List<String> items) => store.kvSet(
    StoreKeys.fetchPending,
    items.isEmpty ? null : jsonEncode(items),
  );

  /// Runs the reloads events asked for; each is crossed off when done. A
  /// failure (offline) keeps it for the next start or foreground.
  Future<void> runPendingFetches() async {
    for (final item in await _pendingFetches()) {
      final colon = item.indexOf(':');
      if (colon < 0) continue;
      final kind = item.substring(0, colon);
      final arg = item.substring(colon + 1);
      try {
        switch (kind) {
          case 'task':
            final id = int.tryParse(arg);
            if (id != null) await _fetchTask(id);
          case 'tlines':
            final id = int.tryParse(arg);
            if (id != null) await _fetchTaskLines(id);
          case 'lines':
            await _fetchNewLines(arg);
          case 'thread':
            await _loadThread(arg);
          case 'conv':
            await _fetchConversation(arg);
        }
      } on Object catch (e, st) {
        onError?.call(e, st);
        continue;
      }
      final left = await _pendingFetches();
      await _savePendingFetches([
        for (final x in left)
          if (x != item) x,
      ]);
    }
  }

  Future<void> _fetchConversation(String key) async {
    final json = await chat.conversation(key);
    final at = _serverNowMicros();
    if (json == null) {
      await store.removeConversation(key, at: at);
    } else {
      await store.putConversation(key, json, at: at);
    }
  }

  Future<void> dispose() async {
    await idle;
    await _hints.close();
  }
}

sealed class _Job {
  const _Job();
}

final class _EventJob extends _Job {
  _EventJob(this.event);
  final LiveEvent event;
  StoredCursor? cursor;
}

final class _CursorJob extends _Job {
  const _CursorJob(this.cursor);
  final StoredCursor cursor;
}

final class _ReloadJob extends _Job {
  const _ReloadJob(this.reason, {this.resumed = false});
  final String reason;

  /// Already written down by an earlier run.
  final bool resumed;
}

final class _SyncedJob extends _Job {
  const _SyncedJob();
}

final class _ChatListJob extends _Job {
  const _ChatListJob();
}
