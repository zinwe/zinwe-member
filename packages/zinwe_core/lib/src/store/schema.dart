import 'package:drift/drift.dart';

part 'schema.g.dart';

// The offline store's tables (specs/v20.md §6.2). Times are UTC microseconds
// since the epoch, so "newer" is one integer compare. Every `json` column holds
// the server's own JSON for that row (REST answer or live event data), so a
// screen rebuilds the API model from it with the zinwe_api `fromJson`.

/// Small values: `live_cursor`, `server_offset_ms`, `tasks_server_time`,
/// `me_json`, `today_json`, `push_settings_json`.
@DataClassName('KvRow')
class Kv extends Table {
  @override
  String get tableName => 'kv';

  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

/// Team chats and the admin chat. [key]: `g12` (group or direct chat 12),
/// `admin` (this member and the owner), `a34` (the owner's chat with member 34).
@DataClassName('ConversationRow')
class Conversations extends Table {
  TextColumn get key => text()();

  /// `group`, `direct` or `admin`.
  TextColumn get kind => text()();
  IntColumn get convId => integer().nullable()();
  TextColumn get title => text().withDefault(const Constant(''))();
  TextColumn get pictureJson => text().nullable()();
  IntColumn get unread => integer().withDefault(const Constant(0))();
  BoolColumn get muted => boolean().withDefault(const Constant(false))();
  BoolColumn get pinned => boolean().withDefault(const Constant(false))();
  TextColumn get lastJson => text().nullable()();

  /// R2: the event `at` this copy came from (or the time of the REST load).
  IntColumn get heldAt => integer()();

  /// R2 tie-break: the event id this copy came from, 0 for REST.
  IntColumn get heldEventId => integer().withDefault(const Constant(0))();

  /// False after `chat.conversation.removed` (kept so a late upsert with an
  /// older `at` cannot bring it back).
  BoolColumn get active => boolean().withDefault(const Constant(true))();
  TextColumn get json => text().withDefault(const Constant('{}'))();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

/// Chat lines (team chat Line and admin chat MessageJSON).
@DataClassName('LineRow')
class Lines extends Table {
  TextColumn get convKey => text()();
  IntColumn get id => integer()();
  IntColumn get at => integer()();
  IntColumn get editedAt => integer().nullable()();

  /// R2: `max(at, edited_at)` for a REST copy, or the event `at` (§3.8).
  IntColumn get heldAt => integer()();
  IntColumn get heldEventId => integer().withDefault(const Constant(0))();
  TextColumn get byJson => text().nullable()();
  TextColumn get body => text().withDefault(const Constant(''))();
  TextColumn get replyToJson => text().nullable()();
  IntColumn get taskId => integer().nullable()();
  TextColumn get fileJson => text().nullable()();
  TextColumn get via => text().withDefault(const Constant(''))();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();
  TextColumn get seenByJson => text().nullable()();
  TextColumn get json => text().withDefault(const Constant('{}'))();

  @override
  Set<Column<Object>> get primaryKey => {convKey, id};
}

/// Lines written on this phone and not confirmed yet: drawn as bubbles with
/// a clock (`sending`) or "Tap to retry" (`failed`).
@DataClassName('PendingLineRow')
class PendingLines extends Table {
  TextColumn get clientRef => text()();
  TextColumn get convKey => text()();
  TextColumn get body => text().withDefault(const Constant(''))();
  IntColumn get replyTo => integer().nullable()();
  TextColumn get via => text().withDefault(const Constant(''))();
  TextColumn get fileRef => text().nullable()();
  IntColumn get createdAt => integer()();

  /// `sending` or `failed`.
  TextColumn get state => text().withDefault(const Constant('sending'))();

  @override
  Set<Column<Object>> get primaryKey => {clientRef};
}

/// Tasks (Task JSON v2) and their tombstones. Every write compares `rev`.
@DataClassName('TaskRow')
class Tasks extends Table {
  IntColumn get id => integer()();
  IntColumn get rev => integer()();
  TextColumn get kind => text().withDefault(const Constant(''))();
  TextColumn get status => text().withDefault(const Constant(''))();
  TextColumn get title => text().withDefault(const Constant(''))();
  TextColumn get dueDate => text().nullable()();
  TextColumn get dueTime => text().nullable()();
  TextColumn get priority => text().withDefault(const Constant('normal'))();
  IntColumn get updatedAt => integer().nullable()();
  IntColumn get createdAt => integer().nullable()();

  /// Null on a tombstone.
  TextColumn get json => text().nullable()();

  /// Removed, deleted or taken away: kept only for its `rev`.
  BoolColumn get tombstone => boolean().withDefault(const Constant(false))();
  TextColumn get removedReason => text().nullable()();

  /// When this copy was written here (prunes old tombstones).
  IntColumn get storedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// The caller's own Day board placements (`task.placed`, by `updated_at`).
@DataClassName('PlacementRow')
class Placements extends Table {
  IntColumn get taskId => integer()();
  TextColumn get board => text()();
  RealColumn get rank => real().nullable()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {taskId};
}

/// Task thread lines (`task_chat_line`); the same message id can also sit in
/// [Lines] under the admin chat (L7): each view dedupes by id.
@DataClassName('TaskLineRow')
class TaskLines extends Table {
  IntColumn get taskId => integer()();
  IntColumn get id => integer()();
  IntColumn get at => integer()();
  TextColumn get byJson => text().nullable()();
  TextColumn get body => text().withDefault(const Constant(''))();

  @override
  Set<Column<Object>> get primaryKey => {taskId, id};
}

/// Read marks: only move forward (core §3.8).
@DataClassName('ReadMarkRow')
class ReadMarks extends Table {
  /// `g12`, `admin`, `a34`, `t812`.
  TextColumn get scopeKey => text()();

  /// `owner`, `m7`, or `line:<id>` for an admin chat line's own state.
  TextColumn get readerKey => text()();
  IntColumn get readAt => integer()();

  /// `read`, `delivered` (admin chat), or `` for plain read times.
  TextColumn get state => text().withDefault(const Constant(''))();

  @override
  Set<Column<Object>> get primaryKey => {scopeKey, readerKey};
}

/// Writes waiting for the server (§6.4). They survive an app kill.
@DataClassName('OutboxRow')
class Outbox extends Table {
  TextColumn get opId => text()();

  /// Order of creation; chat lines go out in this order per conversation.
  IntColumn get seq => integer()();

  /// `chat_line`, `admin_line`, `task_line`, `task_create`, `task_patch`,
  /// `task_action`.
  TextColumn get kind => text()();

  /// `g12`, `admin`, `t812`, `tasks`.
  TextColumn get target => text()();
  TextColumn get payloadJson => text()();

  /// The `client_ref` / `client_id` / `if_rev` sent with it.
  TextColumn get idempotency => text().nullable()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  IntColumn get nextTryAt => integer()();
  TextColumn get lastError => text().nullable()();
  IntColumn get createdAt => integer()();

  /// `ready`, `unsure` (sent, answer lost: read before retrying) or `failed`.
  TextColumn get state => text().withDefault(const Constant('ready'))();

  @override
  Set<Column<Object>> get primaryKey => {opId};
}

/// The last 500 live event ids (core §3.8 dedupe across runs).
@DataClassName('SeenEventRow')
class SeenEvents extends Table {
  TextColumn get id => text()();
  IntColumn get at => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Composer drafts per chat or task.
@DataClassName('DraftRow')
class Drafts extends Table {
  TextColumn get targetKey => text()();
  TextColumn get body => text()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {targetKey};
}

/// One encrypted database per signed-in session (§6.1).
@DriftDatabase(
  tables: [
    Kv,
    Conversations,
    Lines,
    PendingLines,
    Tasks,
    Placements,
    TaskLines,
    ReadMarks,
    Outbox,
    SeenEvents,
    Drafts,
  ],
)
class ZinweDatabase extends _$ZinweDatabase {
  ZinweDatabase(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await customStatement(
        'CREATE INDEX lines_by_conv ON lines (conv_key, id)',
      );
      await customStatement(
        'CREATE INDEX outbox_by_seq ON outbox (state, seq)',
      );
    },
  );
}
