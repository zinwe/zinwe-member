import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:zinwe_api/zinwe_api.dart';

import '../live/types.dart';
import '../storage/key_value_store.dart';
import 'schema.dart';

/// Keys of the `kv` table (specs/v20.md §6.2).
abstract final class StoreKeys {
  static const String liveCursor = 'live_cursor';
  static const String serverOffsetMs = 'server_offset_ms';

  /// `tasks_server_time:<filter>`: the `server_time` of the last full or
  /// delta walk for that filter (the next `changed_since`).
  static String tasksServerTime(String filter) =>
      '$tasksServerTimePrefix$filter';
  static const String meJson = 'me_json';

  /// This member's id (finding an own line after a lost answer).
  static const String selfId = 'self_id';
  static const String todayJson = 'today_json';
  static const String pushSettingsJson = 'push_settings_json';
  static const String chatSettingsJson = 'chat_settings_json';

  /// A reload the live channel asked for that has not finished yet (`fresh`
  /// or `resync`): written with the cursor, cleared when the reload is done,
  /// so a kill in between reloads again at the next start.
  static const String reloadPending = 'reload_pending';

  /// Reloads live events asked for with `fetch: true` (R5), not done yet.
  static const String fetchPending = 'fetch_pending';

  /// When the conversation list was last loaded (local ms).
  static const String chatLoadedAt = 'chat_loaded_at';

  /// When the store last heard from the server (local ms): a live batch, a
  /// `synced`, a REST walk. The 48 h "long gap" counts from it.
  static const String lastSyncedMs = 'last_synced_ms';

  /// `outbox_floor:<target>`: the highest line id an op of this chat (or
  /// task thread) already matched or got back. A lost answer is looked for
  /// above it only, so one server line answers one op.
  static String outboxFloor(String target) => 'outbox_floor:$target';

  /// Prefix of [tasksServerTime] keys.
  static const String tasksServerTimePrefix = 'tasks_server_time:';
}

/// What the store keeps (§6.1 "Kept").
abstract final class StoreLimits {
  static const int linesPerConversation = 200;
  static const Duration lineAge = Duration(days: 30);
  static const Duration doneTaskAge = Duration(days: 30);

  /// Tombstones only guard against late copies; after this they go.
  static const Duration tombstoneAge = Duration(days: 90);

  /// Live event ids kept for dedupe across runs (core §3.8).
  static const int seenEvents = 500;
}

/// A line that carries a Secret card (BE-08 `kind: "secret"`, or any
/// `secret` key): never stored as sent (specs/v20.md §6.1).
bool isSecretLine(Map<String, Object?> json) =>
    json['kind'] == 'secret' || json.containsKey('secret');

/// UTC microseconds of an ISO time, or null.
int? microsOf(Object? iso) {
  if (iso is! String || iso.isEmpty) return null;
  return DateTime.tryParse(iso)?.toUtc().microsecondsSinceEpoch;
}

int? _int(Object? v) => v is num ? v.toInt() : null;

String? _jsonOrNull(Object? v) => v == null ? null : jsonEncode(v);

Map<String, Object?> _map(Object? v) =>
    v is Map<String, Object?> ? v : const <String, Object?>{};

/// The offline store over one session's [ZinweDatabase]. Every write follows
/// the "which copy wins" rules of core §3.8 (R2):
///
/// * tasks by `rev` (a tombstone keeps its `rev`, so a late upsert cannot
///   bring a removed task back);
/// * chat lines and conversations by `at`, ties by the higher event id; a
///   REST copy of a line holds `max(at, edited_at)`; a deleted line never
///   comes back;
/// * read marks only move forward; admin chat line states only upgrade;
/// * `task.placed` by its `updated_at`.
final class LocalStore {
  LocalStore(this.db, {int Function()? nowMicros})
    : _now = nowMicros ?? _wallMicros;

  final ZinweDatabase db;
  final int Function() _now;

  static int _wallMicros() => DateTime.now().toUtc().microsecondsSinceEpoch;

  int get nowMicros => _now();

  /// Runs [action] in one transaction (nested calls join it).
  Future<T> transaction<T>(Future<T> Function() action) =>
      db.transaction(action);

  Future<void> close() => db.close();

  // --- kv ---------------------------------------------------------------

  Future<String?> kvGet(String key) async {
    final row = await (db.select(
      db.kv,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  /// Writes [value]; null deletes the key.
  Future<void> kvSet(String key, String? value) async {
    if (value == null) {
      await (db.delete(db.kv)..where((t) => t.key.equals(key))).go();
    } else {
      await db
          .into(db.kv)
          .insertOnConflictUpdate(KvCompanion.insert(key: key, value: value));
    }
  }

  // --- live cursor (core §3.8 "phones in drift") -------------------------

  Future<StoredCursor?> readCursor() async {
    final raw = await kvGet(StoreKeys.liveCursor);
    if (raw == null) return null;
    try {
      final v = jsonDecode(raw);
      if (v is Map && v['subject'] is String && v['cursor'] is String) {
        return StoredCursor(
          subject: v['subject'] as String,
          cursor: v['cursor'] as String,
        );
      }
    } on FormatException {
      // Broken: start from the server's head.
    }
    return null;
  }

  Future<void> writeCursor(StoredCursor value) => kvSet(
    StoreKeys.liveCursor,
    jsonEncode({'subject': value.subject, 'cursor': value.cursor}),
  );

  /// One-time move of the slot-1 cursor (kept in secure storage under
  /// [oldKey]) into this database. The old key is deleted either way, so
  /// the cursor has one home only. Returns true when a cursor was moved.
  Future<bool> migrateCursorFrom(KeyValueStore old, String oldKey) async {
    String? raw;
    try {
      raw = await old.read(oldKey);
    } on Object {
      return false; // Storage blocked: try again next start.
    }
    if (raw == null) return false;
    var moved = false;
    if (await kvGet(StoreKeys.liveCursor) == null) {
      try {
        final v = jsonDecode(raw);
        if (v is Map && v['subject'] is String && v['cursor'] is String) {
          await transaction(() async {
            await writeCursor(
              StoredCursor(
                subject: v['subject'] as String,
                cursor: v['cursor'] as String,
              ),
            );
            // The channel resumes from this cursor and never says `fresh`,
            // but nothing from before it is held here yet: a full load
            // runs at the next start, whatever the channel does (a1b #12).
            if (!await _hasTasksServerTime()) {
              await kvSet(StoreKeys.reloadPending, 'fresh');
            }
          });
          moved = true;
        }
      } on FormatException {
        // A broken old value is just dropped.
      }
    }
    try {
      await old.delete(oldKey);
    } on Object {
      // The drift copy wins from now on; the old one is never read again.
    }
    return moved;
  }

  Future<bool> _hasTasksServerTime() async {
    final rows =
        await (db.select(db.kv)
              ..where((t) => t.key.like('${StoreKeys.tasksServerTimePrefix}%'))
              ..limit(1))
            .get();
    return rows.isNotEmpty;
  }

  // --- outbox floors -----------------------------------------------------

  /// See [StoreKeys.outboxFloor]; 0 when none.
  Future<int> outboxFloor(String target) async =>
      int.tryParse(await kvGet(StoreKeys.outboxFloor(target)) ?? '') ?? 0;

  /// Raises [target]'s floor to [lineId] (never lowers it).
  Future<void> raiseOutboxFloor(String target, int lineId) async {
    if (lineId <= await outboxFloor(target)) return;
    await kvSet(StoreKeys.outboxFloor(target), '$lineId');
  }

  // --- seen events -------------------------------------------------------

  Future<bool> hasSeen(String eventId) async =>
      eventId.isNotEmpty &&
      await (db.select(
            db.seenEvents,
          )..where((t) => t.id.equals(eventId))).getSingleOrNull() !=
          null;

  Future<void> rememberEvent(String eventId) async {
    if (eventId.isEmpty) return;
    await db
        .into(db.seenEvents)
        .insertOnConflictUpdate(
          SeenEventsCompanion.insert(id: eventId, at: _now()),
        );
    await db.customStatement(
      'DELETE FROM seen_events WHERE id NOT IN '
      '(SELECT id FROM seen_events ORDER BY at DESC, id DESC LIMIT ?)',
      [StoreLimits.seenEvents],
    );
  }

  // --- tasks -------------------------------------------------------------

  Future<TaskRow?> taskRow(int id) =>
      (db.select(db.tasks)..where((t) => t.id.equals(id))).getSingleOrNull();

  /// The `rev` held for [id] (a tombstone's too), or null.
  Future<int?> heldRev(int id) async => (await taskRow(id))?.rev;

  /// Applies one Task JSON (REST answer, live `data.task`). A personal task
  /// with `deleted: true` becomes a tombstone. Returns false when an equal or
  /// newer `rev` is already held.
  Future<bool> putTask(Map<String, Object?> json) async {
    final id = _int(json['id']);
    if (id == null) return false;
    final rev = _int(json['rev']) ?? 0;
    if (json['deleted'] == true) {
      return removeTask(id, rev, 'deleted', kind: '${json['kind'] ?? ''}');
    }
    final held = await taskRow(id);
    if (held != null && rev <= held.rev) return false;
    final due = _map(json['due']);
    await db
        .into(db.tasks)
        .insertOnConflictUpdate(
          TasksCompanion.insert(
            id: Value(id),
            rev: rev,
            kind: Value('${json['kind'] ?? ''}'),
            status: Value('${json['status'] ?? ''}'),
            title: Value('${json['title'] ?? ''}'),
            dueDate: Value(due['date'] as String?),
            dueTime: Value(due['time'] as String?),
            priority: Value('${json['priority'] ?? 'normal'}'),
            updatedAt: Value(microsOf(json['updated_at'])),
            createdAt: Value(microsOf(json['created_at'])),
            json: Value(jsonEncode(json)),
            tombstone: const Value(false),
            removedReason: const Value(null),
            storedAt: _now(),
          ),
        );
    return true;
  }

  /// `task.removed` or a REST tombstone: keeps only the `rev`.
  Future<bool> removeTask(
    int id,
    int rev,
    String reason, {
    String kind = '',
  }) async {
    final held = await taskRow(id);
    if (held != null && rev <= held.rev) return false;
    await db
        .into(db.tasks)
        .insertOnConflictUpdate(
          TasksCompanion.insert(
            id: Value(id),
            rev: rev,
            kind: Value(kind.isNotEmpty ? kind : (held?.kind ?? '')),
            json: const Value(null),
            tombstone: const Value(true),
            removedReason: Value(reason),
            storedAt: _now(),
          ),
        );
    await (db.delete(db.placements)..where((t) => t.taskId.equals(id))).go();
    return true;
  }

  /// After a full load: tasks held here that the server no longer lists
  /// left the caller's set. They turn into tombstones (keeping their `rev`).
  /// Only rows stored at or before [storedBefore] (the walk's start, µs)
  /// count: a task the outbox wrote while the walk ran was simply not on a
  /// page yet (a1b #7).
  Future<int> forgetTasksNotIn(Set<int> listed, {int? storedBefore}) async {
    final rows =
        await (db.select(db.tasks)..where(
              (t) =>
                  t.tombstone.equals(false) &
                  (storedBefore == null
                      ? const Constant(true)
                      : t.storedAt.isSmallerOrEqualValue(storedBefore)),
            ))
            .get();
    var n = 0;
    for (final row in rows) {
      if (listed.contains(row.id)) continue;
      await (db.update(db.tasks)..where((t) => t.id.equals(row.id))).write(
        TasksCompanion(
          json: const Value(null),
          tombstone: const Value(true),
          removedReason: const Value('gone'),
          storedAt: Value(_now()),
        ),
      );
      n++;
    }
    return n;
  }

  /// Every task held (no tombstones), as the API model.
  Future<List<Task>> tasks() async {
    final rows = await (db.select(
      db.tasks,
    )..where((t) => t.tombstone.equals(false))).get();
    return [for (final r in rows) ?_decodeTask(r)];
  }

  /// [tasks], live.
  Stream<List<Task>> watchTasks() =>
      (db.select(db.tasks)..where((t) => t.tombstone.equals(false)))
          .watch()
          .map((rows) => [for (final r in rows) ?_decodeTask(r)]);

  Future<Task?> task(int id) async {
    final row = await taskRow(id);
    return row == null ? null : _decodeTask(row);
  }

  static Task? _decodeTask(TaskRow row) {
    final raw = row.json;
    if (row.tombstone || raw == null) return null;
    try {
      final v = jsonDecode(raw);
      return v is Map<String, Object?> ? Task.fromJson(v) : null;
    } on Object {
      return null; // A row this build can't read is skipped, not fatal.
    }
  }

  // --- Day board placements ----------------------------------------------

  /// `task.placed` / a `PUT …/place/` answer: only a newer `updated_at`.
  Future<bool> putPlacement(
    int taskId,
    Map<String, Object?> board,
    Object? updatedAt,
  ) async {
    final at = microsOf(updatedAt);
    if (at == null) return false;
    final held = await (db.select(
      db.placements,
    )..where((t) => t.taskId.equals(taskId))).getSingleOrNull();
    if (held != null && at <= held.updatedAt) return false;
    final rank = board['rank'];
    await db
        .into(db.placements)
        .insertOnConflictUpdate(
          PlacementsCompanion.insert(
            taskId: Value(taskId),
            board: '${board['lane'] ?? ''}',
            rank: Value(rank is num ? rank.toDouble() : null),
            updatedAt: at,
          ),
        );
    return true;
  }

  Future<PlacementRow?> placement(int taskId) => (db.select(
    db.placements,
  )..where((t) => t.taskId.equals(taskId))).getSingleOrNull();

  // --- task thread lines -------------------------------------------------

  Future<void> putTaskLine(int taskId, Map<String, Object?> line) async {
    final id = _int(line['id']);
    if (id == null) return;
    await db
        .into(db.taskLines)
        .insertOnConflictUpdate(
          TaskLinesCompanion.insert(
            taskId: taskId,
            id: id,
            at: microsOf(line['at']) ?? _now(),
            byJson: Value(_jsonOrNull(line['by'])),
            body: Value('${line['body'] ?? ''}'),
          ),
        );
  }

  Future<List<TaskLineRow>> taskLines(int taskId) =>
      (db.select(db.taskLines)
            ..where((t) => t.taskId.equals(taskId))
            ..orderBy([(t) => OrderingTerm.asc(t.id)]))
          .get();

  // --- conversations -----------------------------------------------------

  Future<ConversationRow?> conversation(String key) => (db.select(
    db.conversations,
  )..where((t) => t.key.equals(key))).getSingleOrNull();

  static bool _wins(int at, int eventId, int heldAt, int heldEventId) =>
      at > heldAt || (at == heldAt && eventId >= heldEventId);

  /// Applies a ConversationJSON (C1/C2 or `chat.conversation.upsert`) if
  /// [at] (event `at`, or the load time for REST) wins.
  Future<bool> putConversation(
    String key,
    Map<String, Object?> json, {
    required int at,
    int eventId = 0,
  }) async {
    final held = await conversation(key);
    if (held != null && !_wins(at, eventId, held.heldAt, held.heldEventId)) {
      return false;
    }
    await db
        .into(db.conversations)
        .insertOnConflictUpdate(
          ConversationsCompanion.insert(
            key: key,
            kind: '${json['kind'] ?? 'group'}',
            convId: Value(_int(json['id'])),
            title: Value('${json['name'] ?? json['title'] ?? ''}'),
            pictureJson: Value(_jsonOrNull(json['picture'])),
            unread: Value(_int(json['unread']) ?? 0),
            muted: Value(json['muted'] == true),
            pinned: Value(json['pinned'] == true),
            lastJson: Value(_jsonOrNull(json['last'])),
            heldAt: at,
            heldEventId: Value(eventId),
            active: const Value(true),
            json: Value(jsonEncode(json)),
          ),
        );
    return true;
  }

  /// The person read [key] here (a 2xx from the read call): its unread count
  /// goes to 0 at once, live channel on or off (a1c #5, #20). Only the
  /// count changes; the row's `held_at` stays, so the next list load or
  /// event still decides the rest.
  Future<void> markConversationRead(String key) async {
    final held = await conversation(key);
    if (held == null || held.unread == 0) return;
    final json = _decodeMap(held.json);
    await (db.update(db.conversations)..where((t) => t.key.equals(key))).write(
      ConversationsCompanion(
        unread: const Value(0),
        json: Value(jsonEncode({...json, 'unread': 0})),
      ),
    );
  }

  /// `chat.conversation.removed`: same `at` rule (it is not final, X-09).
  Future<bool> removeConversation(
    String key, {
    required int at,
    int eventId = 0,
  }) async {
    final held = await conversation(key);
    if (held != null && !_wins(at, eventId, held.heldAt, held.heldEventId)) {
      return false;
    }
    await db
        .into(db.conversations)
        .insertOnConflictUpdate(
          ConversationsCompanion.insert(
            key: key,
            kind: held?.kind ?? 'group',
            convId: Value(held?.convId),
            heldAt: at,
            heldEventId: Value(eventId),
            active: const Value(false),
          ),
        );
    await (db.delete(db.lines)..where((t) => t.convKey.equals(key))).go();
    return true;
  }

  /// After a full list load: chats held here that the list no longer has
  /// are gone for this person (keys in [keep] stay, e.g. `admin`).
  Future<void> deactivateConversationsNotIn(
    Set<String> listed, {
    required int at,
    Set<String> keep = const {},
  }) async {
    final rows = await (db.select(
      db.conversations,
    )..where((t) => t.active.equals(true))).get();
    for (final row in rows) {
      if (listed.contains(row.key) || keep.contains(row.key)) continue;
      await removeConversation(row.key, at: at);
    }
  }

  /// Active chats: pinned first, then by the time of their last line
  /// (newest first), then by key. Not by `held_at`: a REST load stamps every
  /// row with the same time (a1b #9).
  Future<List<ConversationRow>> conversations() async =>
      _sortConversations(await _activeConversations().get());

  Stream<List<ConversationRow>> watchConversations() =>
      _activeConversations().watch().map(_sortConversations);

  SimpleSelectStatement<$ConversationsTable, ConversationRow>
  _activeConversations() =>
      db.select(db.conversations)..where((t) => t.active.equals(true));

  static List<ConversationRow> _sortConversations(List<ConversationRow> rows) {
    final last = {for (final r in rows) r.key: lastLineAt(r)};
    return [...rows]..sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      final byTime = last[b.key]!.compareTo(last[a.key]!);
      return byTime != 0 ? byTime : a.key.compareTo(b.key);
    });
  }

  /// When [row]'s last line was posted (µs): `last_message_at`, else
  /// `last.at`, else 0.
  static int lastLineAt(ConversationRow row) {
    try {
      final v = jsonDecode(row.json);
      if (v is Map<String, Object?>) {
        final last = v['last'];
        return microsOf(v['last_message_at']) ??
            (last is Map<String, Object?> ? microsOf(last['at']) : null) ??
            0;
      }
    } on FormatException {
      // Fall through.
    }
    return 0;
  }

  // --- chat lines --------------------------------------------------------

  Future<LineRow?> line(String convKey, int id) =>
      (db.select(db.lines)
            ..where((t) => t.convKey.equals(convKey) & t.id.equals(id)))
          .getSingleOrNull();

  /// Applies a team chat Line. [eventAt] = the envelope `at` (live) or null
  /// for a REST copy, which then holds `max(at, edited_at)`.
  Future<bool> putChatLine(
    String convKey,
    Map<String, Object?> json, {
    int? eventAt,
    int eventId = 0,
  }) {
    final by = json['by'];
    final at = microsOf(json['at']);
    return _putLine(
      convKey,
      json,
      id: _int(json['id']),
      at: at,
      editedAt: microsOf(json['edited_at']),
      eventAt: eventAt,
      eventId: eventId,
      by: by,
      body: '${json['body'] ?? ''}',
      replyTo: json['reply_to'],
      taskId: _int(json['task_id']),
      file: json['file'],
      deleted: json['deleted'] == true,
      seenBy: json['seen_by'],
    );
  }

  /// Applies an admin chat MessageJSON (`created_at`, `sender`,
  /// `about_task`).
  Future<bool> putAdminLine(
    String convKey,
    Map<String, Object?> json, {
    int? eventAt,
    int eventId = 0,
  }) => _putLine(
    convKey,
    json,
    id: _int(json['id']),
    at: microsOf(json['created_at']),
    editedAt: microsOf(json['edited_at']),
    eventAt: eventAt,
    eventId: eventId,
    by: {'kind': '${json['sender'] ?? ''}'},
    body: '${json['body'] ?? json['title'] ?? ''}',
    replyTo: null,
    taskId: _int(json['about_task']),
    file: json['file'],
    deleted: false,
    seenBy: null,
  );

  Future<bool> _putLine(
    String convKey,
    Map<String, Object?> json, {
    required int? id,
    required int? at,
    required int? editedAt,
    required int? eventAt,
    required int eventId,
    required Object? by,
    required String body,
    required Object? replyTo,
    required int? taskId,
    required Object? file,
    required bool deleted,
    required Object? seenBy,
  }) async {
    if (id == null) return false;
    if (isSecretLine(json)) {
      // §6.1: a Secret card is cached as its id and title only; its value
      // is fetched on reveal and held in memory.
      json = {
        'id': id,
        'kind': 'secret',
        'title': json['title'] is String ? json['title'] : 'Secret card',
        'at': json['at'] ?? json['created_at'],
      };
      body = 'Secret card';
      file = null;
      replyTo = null;
    }
    final own = at ?? _now();
    final heldAt =
        eventAt ?? (editedAt != null && editedAt > own ? editedAt : own);
    final held = await line(convKey, id);
    if (held != null) {
      if (held.deleted && !deleted) return false; // never comes back
      if (!_wins(heldAt, eventId, held.heldAt, held.heldEventId)) {
        return false;
      }
    }
    await db
        .into(db.lines)
        .insertOnConflictUpdate(
          LinesCompanion.insert(
            convKey: convKey,
            id: id,
            at: own,
            editedAt: Value(editedAt),
            heldAt: heldAt,
            heldEventId: Value(eventId),
            byJson: Value(_jsonOrNull(by)),
            body: Value(deleted ? '' : body),
            replyToJson: Value(_jsonOrNull(replyTo)),
            taskId: Value(taskId),
            fileJson: Value(deleted ? null : _jsonOrNull(file)),
            via: Value('${json['via'] ?? ''}'),
            deleted: Value(deleted),
            seenByJson: Value(_jsonOrNull(seenBy)),
            json: Value(jsonEncode(json)),
          ),
        );
    return true;
  }

  /// `chat.message.deleted`: always applies, and the text goes at once.
  /// The row keeps a readable line JSON (`id`, `by`, `at`, `deleted: true`;
  /// no body, file or reply), so a thread can still draw "This message was
  /// deleted" in its place (a1c #2).
  Future<void> deleteChatLine(String convKey, int id, {int? at}) async {
    final held = await line(convKey, id);
    final when = at ?? _now();
    final heldJson = _decodeMap(held?.json);
    final by = held?.byJson == null ? null : _decodeMap(held!.byJson);
    final kept = <String, Object?>{
      'id': id,
      'by': ?(by ?? heldJson['by']),
      'at':
          heldJson['at'] ??
          heldJson['created_at'] ??
          DateTime.fromMicrosecondsSinceEpoch(
            held?.at ?? when,
            isUtc: true,
          ).toIso8601String(),
      'body': '',
      'deleted': true,
    };
    await db
        .into(db.lines)
        .insertOnConflictUpdate(
          LinesCompanion.insert(
            convKey: convKey,
            id: id,
            at: held?.at ?? when,
            heldAt: when,
            byJson: Value(held?.byJson),
            body: const Value(''),
            fileJson: const Value(null),
            replyToJson: const Value(null),
            deleted: const Value(true),
            json: Value(jsonEncode(kept)),
          ),
        );
  }

  static Map<String, Object?> _decodeMap(String? text) {
    if (text == null || text.isEmpty) return const {};
    try {
      final v = jsonDecode(text);
      return v is Map<String, Object?> ? v : const {};
    } on FormatException {
      return const {};
    }
  }

  /// Every held line of [convKey] goes (a thread whose gap was too wide to
  /// fill: the newest page is loaded fresh, a1c #4).
  Future<void> clearLines(String convKey) =>
      (db.delete(db.lines)..where((t) => t.convKey.equals(convKey))).go();

  /// `admin_chat.message.deleted` (core C45): the line goes.
  Future<void> dropLine(String convKey, int id) => (db.delete(
    db.lines,
  )..where((t) => t.convKey.equals(convKey) & t.id.equals(id))).go();

  /// The newest lines first, at most [limit].
  Future<List<LineRow>> lines(String convKey, {int limit = 50}) =>
      (db.select(db.lines)
            ..where((t) => t.convKey.equals(convKey))
            ..orderBy([(t) => OrderingTerm.desc(t.id)])
            ..limit(limit))
          .get();

  Stream<List<LineRow>> watchLines(String convKey, {int limit = 200}) =>
      (db.select(db.lines)
            ..where((t) => t.convKey.equals(convKey))
            ..orderBy([(t) => OrderingTerm.desc(t.id)])
            ..limit(limit))
          .watch();

  Future<int?> highestLineId(String convKey) async {
    final max = db.lines.id.max();
    final row =
        await (db.selectOnly(db.lines)
              ..addColumns([max])
              ..where(db.lines.convKey.equals(convKey)))
            .getSingle();
    return row.read(max);
  }

  Future<int?> lowestLineId(String convKey) async {
    final min = db.lines.id.min();
    final row =
        await (db.selectOnly(db.lines)
              ..addColumns([min])
              ..where(db.lines.convKey.equals(convKey)))
            .getSingle();
    return row.read(min);
  }

  // --- pending lines -----------------------------------------------------

  Future<void> addPendingLine(PendingLinesCompanion row) =>
      db.into(db.pendingLines).insertOnConflictUpdate(row);

  Future<void> setPendingState(String clientRef, String state) =>
      (db.update(db.pendingLines)..where((t) => t.clientRef.equals(clientRef)))
          .write(PendingLinesCompanion(state: Value(state)));

  Future<void> removePendingLine(String clientRef) => (db.delete(
    db.pendingLines,
  )..where((t) => t.clientRef.equals(clientRef))).go();

  Future<PendingLineRow?> pendingLine(String clientRef) => (db.select(
    db.pendingLines,
  )..where((t) => t.clientRef.equals(clientRef))).getSingleOrNull();

  Future<List<PendingLineRow>> pendingLines(String convKey) =>
      (db.select(db.pendingLines)
            ..where((t) => t.convKey.equals(convKey))
            ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
          .get();

  Stream<List<PendingLineRow>> watchPendingLines(String convKey) =>
      (db.select(db.pendingLines)
            ..where((t) => t.convKey.equals(convKey))
            ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
          .watch();

  // --- read marks ----------------------------------------------------------

  /// A read time: only moves forward.
  Future<bool> markRead(String scope, String reader, int readAt) async {
    final held = await _mark(scope, reader);
    if (held != null && readAt <= held.readAt) return false;
    await db
        .into(db.readMarks)
        .insertOnConflictUpdate(
          ReadMarksCompanion.insert(
            scopeKey: scope,
            readerKey: reader,
            readAt: readAt,
          ),
        );
    return true;
  }

  /// An admin chat line's state for one [side]: none → `delivered` →
  /// `read`, never back.
  Future<bool> markLineState(
    String scope,
    int lineId,
    String side,
    String state,
    int at,
  ) async {
    final reader = 'line:$lineId:$side';
    final held = await _mark(scope, reader);
    if (held != null && _stateRank(state) <= _stateRank(held.state)) {
      return false;
    }
    await db
        .into(db.readMarks)
        .insertOnConflictUpdate(
          ReadMarksCompanion.insert(
            scopeKey: scope,
            readerKey: reader,
            readAt: at,
            state: Value(state),
          ),
        );
    return true;
  }

  static int _stateRank(String state) => switch (state) {
    'read' => 2,
    'delivered' => 1,
    _ => 0,
  };

  Future<ReadMarkRow?> _mark(String scope, String reader) =>
      (db.select(db.readMarks)..where(
            (t) => t.scopeKey.equals(scope) & t.readerKey.equals(reader),
          ))
          .getSingleOrNull();

  Future<List<ReadMarkRow>> readMarks(String scope) =>
      (db.select(db.readMarks)..where((t) => t.scopeKey.equals(scope))).get();

  // --- drafts --------------------------------------------------------------

  Future<String?> draft(String target) async => (await (db.select(
    db.drafts,
  )..where((t) => t.targetKey.equals(target))).getSingleOrNull())?.body;

  /// An empty [text] deletes the draft.
  Future<void> setDraft(String target, String text) async {
    if (text.trim().isEmpty) {
      await (db.delete(
        db.drafts,
      )..where((t) => t.targetKey.equals(target))).go();
      return;
    }
    await db
        .into(db.drafts)
        .insertOnConflictUpdate(
          DraftsCompanion.insert(
            targetKey: target,
            body: text,
            updatedAt: _now(),
          ),
        );
  }

  // --- keep rules (§6.1) ---------------------------------------------------

  /// Drops what the store no longer keeps: lines past the newest 200 per
  /// chat or older than 30 days, done tasks not changed for 30 days, and
  /// tombstones older than 90 days.
  Future<void> prune() => transaction(() async {
    final now = _now();
    await db.customStatement('DELETE FROM lines WHERE at < ?', [
      now - StoreLimits.lineAge.inMicroseconds,
    ]);
    await db.customStatement(
      'DELETE FROM lines WHERE rowid IN (SELECT rowid FROM '
      '(SELECT rowid, ROW_NUMBER() OVER '
      '(PARTITION BY conv_key ORDER BY id DESC) AS n FROM lines) '
      'WHERE n > ?)',
      [StoreLimits.linesPerConversation],
    );
    final doneCut = now - StoreLimits.doneTaskAge.inMicroseconds;
    await db.customStatement(
      "DELETE FROM tasks WHERE tombstone = 0 AND status = 'done' AND "
      'COALESCE(updated_at, stored_at) < ?',
      [doneCut],
    );
    await db.customStatement(
      'DELETE FROM tasks WHERE tombstone = 1 AND stored_at < ?',
      [now - StoreLimits.tombstoneAge.inMicroseconds],
    );
    await db.customStatement(
      'DELETE FROM task_lines WHERE task_id NOT IN '
      '(SELECT id FROM tasks WHERE tombstone = 0)',
    );
    await db.customStatement(
      'DELETE FROM placements WHERE task_id NOT IN '
      '(SELECT id FROM tasks WHERE tombstone = 0)',
    );
  });
}
