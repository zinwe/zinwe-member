/// Which copy wins (core §3.8, §13 R2 / F5b / L10) and the `fetch: true`
/// reload targets (§3.6, R5). Pure helpers the screens use when they apply
/// live events next to REST copies. Port of the web client's `order.ts`.
///
/// - Tasks: an event or answer whose `rev` ≤ the held `rev` is dropped (keep
///   a tombstone `rev` after `task.removed`).
/// - Chat lines, admin chat lines, conversations, `chat.settings`: apply only
///   if the envelope `at` is newer or equal; ties → higher event `id`. A REST
///   copy of a line is held at `max(own time, edited_at)`.
/// - Read marks only move forward; `admin_chat.read` only upgrades a line.
/// - `task.placed`: apply only if its `updated_at` is newer.
/// - A lower event id is never dropped for being lower (late commits, §3.8).
library;

import 'package:flutter/foundation.dart';

import 'ids.dart';
import 'machine.dart' show ServerClock;
import 'types.dart';

// ---- time ----

final RegExp _iso = RegExp(
  r'^(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}(?::\d{2})?)(?:\.(\d+))?(Z|[+-]\d{2}:?\d{2})?$',
  caseSensitive: false,
);

/// Microseconds since the epoch for an ISO time, keeping the server's
/// microseconds. `null` when it can't be read. A time without a zone is read
/// as UTC (the server always sends one).
int? isoMicros(String? iso) {
  if (iso == null || iso.isEmpty) return null;
  final m = _iso.firstMatch(iso.trim());
  if (m == null) return null;
  var zone = m.group(3) ?? 'Z';
  if (zone.length == 5 && !zone.contains(':')) {
    zone = '${zone.substring(0, 3)}:${zone.substring(3)}';
  }
  final base = DateTime.tryParse('${m.group(1)}$zone');
  if (base == null) return null;
  final frac = (m.group(2) ?? '').padRight(6, '0').substring(0, 6);
  return base.millisecondsSinceEpoch * 1000 + int.parse(frac);
}

/// -1, 0 or 1 by time; an unreadable time sorts first.
int cmpTime(String? a, String? b) {
  final x = isoMicros(a);
  final y = isoMicros(b);
  if (x == null || y == null) {
    if (x == y) return 0;
    return x == null ? -1 : 1;
  }
  return x.compareTo(y).sign;
}

/// The later of two times (null loses).
String? laterTime(String? a, String? b) {
  if (a == null || a.isEmpty) return b;
  if (b == null || b.isEmpty) return a;
  return cmpTime(a, b) >= 0 ? a : b;
}

// ---- snapshots ----

/// What a screen holds for one object: the envelope `at` + event `id` it
/// came from, or a REST time ([id] null).
@immutable
final class Stamp {
  const Stamp({required this.at, this.id});

  final String at;
  final String? id;

  @override
  bool operator ==(Object other) =>
      other is Stamp && other.at == at && other.id == id;

  @override
  int get hashCode => Object.hash(at, id);

  @override
  String toString() => 'Stamp($at, $id)';
}

/// Stamp of an event (use it after applying the event).
Stamp stampOf(LiveEvent ev) => Stamp(at: ev.at, id: ev.id);

/// Stamp of a line loaded over REST (L10): `max(own time, edited_at)`, own
/// time = Line `at` or MessageJSON `created_at`.
Stamp restLineStamp({String? at, String? createdAt, String? editedAt}) =>
    Stamp(at: laterTime(at ?? createdAt, editedAt) ?? '');

/// Apply a snapshot event? Newer-or-equal `at` wins; on a tie the higher
/// event id wins (a REST copy loses a tie).
bool snapshotWins(Stamp? held, LiveEvent ev) {
  if (held == null || held.at.isEmpty) return true;
  final c = cmpTime(ev.at, held.at);
  if (c != 0) return c > 0;
  final heldId = held.id;
  if (heldId == null) return true;
  return cmpId(ev.id, heldId) >= 0;
}

// ---- tasks ----

/// Apply a `task.upsert` / `task.removed` (or a REST answer) with [rev]?
/// Only when it is newer than the held rev.
bool taskRevWins(int? heldRev, int rev) => heldRev == null || rev > heldRev;

/// Apply a `task.placed`? Only when its `updated_at` is newer.
bool placementWins(String? heldUpdatedAt, String updatedAt) =>
    heldUpdatedAt == null ||
    heldUpdatedAt.isEmpty ||
    cmpTime(updatedAt, heldUpdatedAt) > 0;

// ---- read marks ----

/// Move a reader's read mark (`chat.read`, `task.chat.read`)? Only forward.
bool readMarkWins(String? heldReadAt, String readAt) =>
    heldReadAt == null || heldReadAt.isEmpty || cmpTime(readAt, heldReadAt) > 0;

enum DeliveryState { none, delivered, read }

/// `admin_chat.read` only upgrades a line: none → delivered → read.
DeliveryState upgradeDelivery(DeliveryState? held, DeliveryState incoming) {
  final h = held ?? DeliveryState.none;
  return incoming.index > h.index ? incoming : h;
}

// ---- lists keyed by id (one line shown once per view, L7) ----

/// Put [item] into [list] by id: a new id is appended, a known id is
/// replaced only when `wins(old, item)`. Returns the same list when nothing
/// changed.
List<T> upsertById<T>(
  List<T> list,
  T item, {
  required Object Function(T) idOf,
  bool Function(T held, T next)? wins,
}) {
  final key = '${idOf(item)}';
  final i = list.indexWhere((x) => '${idOf(x)}' == key);
  if (i == -1) return [...list, item];
  if (wins != null && !wins(list[i], item)) return list;
  return [...list]..[i] = item;
}

// ---- undo countdown (F5b, D1) ----

/// Seconds left on an Undo, from `my_undo.until` and the server clock
/// (latest `ready` / `hb` / long-poll `server_time` + local time since).
/// Never from `seconds_left` inside an event: it is stale after a replay.
int undoSecondsLeft(String? until, ServerClock? clock, int localNowMs) {
  if (until == null || until.isEmpty) return 0;
  final end = DateTime.tryParse(until);
  if (end == null) return 0;
  final serverNow = clock == null
      ? localNowMs
      : clock.server + (localNowMs - clock.local);
  final left = (end.millisecondsSinceEpoch - serverNow) / 1000;
  return left <= 0 ? 0 : left.ceil();
}

// ---- fetch: true (R5, §3.6) ----

enum ReloadKind {
  /// `GET /api/tasks/<id>/` when `rev` is newer than the held one.
  task,

  /// The thread's `messages/?after=<highest line id held>`.
  chatNew,

  /// The open thread's last page.
  chatEdited,

  /// The conversation GET.
  conversation,

  /// The admin chat list.
  adminChat,

  /// `GET …/tasks/<id>/chat/?after=`.
  taskChat,
}

/// What to reload over REST for an event with `fetch: true`.
@immutable
final class ReloadTarget {
  const ReloadTarget(this.kind, {this.id, this.lineId, this.rev});

  final ReloadKind kind;

  /// Task id, conversation id or member id, by [kind].
  final int? id;

  /// Line id or admin message id.
  final int? lineId;
  final int? rev;

  @override
  bool operator ==(Object other) =>
      other is ReloadTarget &&
      other.kind == kind &&
      other.id == id &&
      other.lineId == lineId &&
      other.rev == rev;

  @override
  int get hashCode => Object.hash(kind, id, lineId, rev);

  @override
  String toString() => 'ReloadTarget($kind, $id, $lineId, $rev)';
}

int? _num(Object? data, String key) {
  if (data is! Map) return null;
  final v = data[key];
  if (v is num && v.isFinite) return v.toInt();
  if (v is String) return int.tryParse(v);
  return null;
}

/// For an event with `fetch: true`: what to reload over REST. `null` when
/// the event is whole (or of a type never cut).
ReloadTarget? reloadTarget(LiveEvent ev) {
  if (!ev.fetch) return null;
  final d = ev.data;
  switch (ev.type) {
    case 'task.upsert':
      final taskId = _num(d, 'task_id');
      final rev = _num(d, 'rev');
      return taskId == null || rev == null
          ? null
          : ReloadTarget(ReloadKind.task, id: taskId, rev: rev);
    case 'chat.message.new':
    case 'chat.message.edited':
      final conversationId = _num(d, 'conversation_id');
      final lineId = _num(d, 'line_id');
      if (conversationId == null || lineId == null) return null;
      return ReloadTarget(
        ev.type == 'chat.message.new'
            ? ReloadKind.chatNew
            : ReloadKind.chatEdited,
        id: conversationId,
        lineId: lineId,
      );
    case 'chat.conversation.upsert':
      final conversationId = _num(d, 'conversation_id');
      return conversationId == null
          ? null
          : ReloadTarget(ReloadKind.conversation, id: conversationId);
    case 'admin_chat.message.new':
    case 'admin_chat.message.updated':
      final memberId = _num(d, 'member_id');
      final messageId = _num(d, 'message_id');
      return memberId == null || messageId == null
          ? null
          : ReloadTarget(ReloadKind.adminChat, id: memberId, lineId: messageId);
    case 'task.chat.message.new':
      final taskId = _num(d, 'task_id');
      final lineId = _num(d, 'line_id');
      return taskId == null || lineId == null
          ? null
          : ReloadTarget(ReloadKind.taskChat, id: taskId, lineId: lineId);
    default:
      return null;
  }
}
