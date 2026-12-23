import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:zinwe_api/zinwe_api.dart';

import '../storage/key_value_store.dart';
import 'chat_source.dart';
import 'local_store.dart';
import 'schema.dart';

/// Op kinds (specs/v20.md §6.2 `outbox.kind`).
abstract final class OutboxKind {
  static const String chatLine = 'chat_line';
  static const String adminLine = 'admin_line';
  static const String taskLine = 'task_line';
  static const String taskCreate = 'task_create';
  static const String taskPatch = 'task_patch';
  static const String taskAction = 'task_action';
}

/// Op states.
abstract final class OutboxState {
  /// Waiting for its time.
  static const String ready = 'ready';

  /// Sent, answer lost (or the app died while it was out): read before
  /// sending again.
  static const String unsure = 'unsure';

  /// Gave up: chat lines show "Tap to retry".
  static const String failed = 'failed';
}

/// Something a screen should say about a queued write.
enum OutboxNoticeKind {
  /// 409 `conflict` on a personal edit: "Changed on another device".
  changedElsewhere,

  /// The server refused it for good (400 / 403 / 404 …); [OutboxNotice.detail]
  /// has its sentence.
  refused,

  /// Not sent for 24 hours.
  failed,
}

final class OutboxNotice {
  const OutboxNotice(this.kind, {required this.opId, this.taskId, this.detail});

  final OutboxNoticeKind kind;
  final String opId;
  final int? taskId;
  final String? detail;

  /// The line a toast shows.
  String get message => switch (kind) {
    OutboxNoticeKind.changedElsewhere => 'Changed on another device',
    OutboxNoticeKind.refused => detail ?? "That change wasn't saved.",
    OutboxNoticeKind.failed => detail ?? "Couldn't send. Tap to retry.",
  };
}

/// Writes made offline, kept in drift until the server has them (§6.4).
///
/// * Chat lines go out in order per conversation and retry with the same
///   `client_ref`. A line whose answer was lost is first looked for in the
///   thread, except after a dropped connection on a server that says it
///   de-duplicates `client_ref` (core C49, `chat_client_ref_dedupe` from
///   `GET /api/app/version/`, L78(1)): that line goes back to `ready` and is
///   sent again without a read while the first try is under
///   [dedupeWindow] old; past that it is read first again.
/// * Ops on one task (edits, actions, thread lines) go out in order too, and
///   a queued edit's `if_rev` follows the `rev` the op before it returned, so
///   two offline edits of one task never conflict with each other.
/// * Task create retries with the same `client_id` (tasks §6.5; L20).
/// * Personal edits send `if_rev`; 409 `conflict` reloads the task and says
///   "Changed on another device".
/// * Edits, task actions and task thread lines are read first after a lost
///   answer (an edit that landed would 409 against itself; actions and lines
///   are not idempotent), and the op is dropped when it already landed. Only
///   this member's own rows count.
/// * `undo` is never queued (it needs the 5-minute window).
/// * Backoff 2, 4, 8 … 60 s; a 429 waits its `retry_after`; after 24 hours a
///   chat line is `failed` ("Tap to retry") and a task op is dropped with a
///   notice. 401 stops (the session ends and the store is wiped); 403
///   `consent_required` and 426 stop and keep every op.
/// * An op is marked `unsure` before it goes out, so an app killed while a
///   request was in flight reads first after the restart. It stays `unsure`
///   until a read shows where it stands: only a request that surely never
///   left the phone (the connection never opened) goes back to `ready`.
final class Outbox {
  Outbox({
    required this.store,
    required this.chat,
    required this.tasks,
    this.selfMemberId,
    this.chatRefDedupe,
    int Function()? nowMs,
    Random? random,
    this.onError,
    this.autoRun = true,
  }) : _nowMs = nowMs ?? _wallMs,
       _random = random ?? Random.secure();

  final LocalStore store;
  final ChatSource chat;
  final TasksApi tasks;

  /// This member's id (to find an own line in a thread), when known.
  final Future<int?> Function()? selfMemberId;

  /// True while the server advertises `chat_client_ref_dedupe` (L78(1)).
  /// Asked at the moment it matters, so a later version check counts.
  final bool Function()? chatRefDedupe;
  final int Function() _nowMs;
  final Random _random;
  final void Function(Object error, StackTrace stack)? onError;

  /// A queued op starts a run at once, and after each run a timer runs it
  /// again when the next op is due. Tests turn it off and call [run].
  final bool autoRun;
  Timer? _timer;
  bool _disposed = false;

  static int _wallMs() => DateTime.now().millisecondsSinceEpoch;

  static const Duration giveUpAfter = Duration(hours: 24);
  static const List<int> backoffSeconds = [2, 4, 8, 16, 32, 60];

  /// Lines and tasks this far before an op's time still count as "that
  /// op" when looking for it on the server (phone and server clocks).
  static const Duration clockSkew = Duration(minutes: 2);

  /// How long after a dropped POST a chat line may still go again without
  /// a read: the server's 10 minutes (core C49) less a margin for clocks
  /// and a slow request.
  static const Duration dedupeWindow = Duration(minutes: 9);

  /// `last_error` of a chat line put back to `ready` after a dropped
  /// connection on a de-duplicating server; `@<ms>` is when it dropped.
  static const String droppedMark = 'dropped, server de-duplicates';

  /// When the first dropped POST of [row] went out, if it carries the mark.
  static int? droppedAt(OutboxRow row) {
    final why = row.lastError;
    if (why == null || !why.startsWith('$droppedMark@')) return null;
    return int.tryParse(why.substring(droppedMark.length + 1));
  }

  final StreamController<OutboxNotice> _notices = StreamController.broadcast();
  Future<void>? _running;
  bool _again = false;

  Stream<OutboxNotice> get notices => _notices.stream;

  static Duration backoff(int attempts) => Duration(
    seconds:
        backoffSeconds[min(max(attempts - 1, 0), backoffSeconds.length - 1)],
  );

  // --- queueing ------------------------------------------------------------

  /// Queues a chat line and shows it as a bubble with a clock at once.
  /// Returns its `client_ref`.
  ///
  /// A file goes with [fileId] (a ready upload this member registered) or
  /// [fileRef] (a file already shared in the company: the server copies
  /// it, member-api C5 / A2). [fileShown] is the FileJSON the waiting bubble
  /// draws until the line lands; it is kept in the pending line only.
  Future<String> sendLine(
    String convKey,
    String body, {
    int? replyTo,
    String via = '',
    String? fileId,
    String? fileRef,
    Map<String, Object?>? fileShown,
  }) async {
    if (fileId != null && fileRef != null) {
      throw ArgumentError('A line carries a file id or a file ref, not both');
    }
    final ref = uuidV4(_random);
    final now = _nowMs();
    await store.transaction(() async {
      await store.addPendingLine(
        PendingLinesCompanion.insert(
          clientRef: ref,
          convKey: convKey,
          body: Value(body),
          replyTo: Value(replyTo),
          via: Value(via),
          fileRef: Value(
            fileId == null && fileRef == null
                ? null
                : jsonEncode({
                    'file_id': ?fileId,
                    'file_ref': ?fileRef,
                    'file': ?fileShown,
                  }),
          ),
          createdAt: now * 1000,
        ),
      );
      await _insert(
        kind: chat.isAdmin(convKey)
            ? OutboxKind.adminLine
            : OutboxKind.chatLine,
        target: convKey,
        payload: {
          'body': body,
          'reply_to': ?replyTo,
          'client_ref': ref,
          if (via.isNotEmpty) 'via': via,
          'file_id': ?fileId,
          'file_ref': ?fileRef,
          // Phone-only: what a lost answer is matched on (a Drive ref is
          // copied into a new row, so its name and size are what is left).
          // Never sent ([_wire]).
          if (fileRef != null && fileShown?['name'] is String)
            _localFileName: fileShown!['name'],
          if (fileRef != null && fileShown?['size'] is num)
            _localFileSize: fileShown!['size'],
        },
        idempotency: ref,
      );
    });
    _kick();
    return ref;
  }

  /// Queues `POST /api/tasks/` (tasks §6.5). A `client_id` is made when
  /// [body] has none. Returns it.
  Future<String> createTask(Map<String, Object?> body) async {
    final given = body['client_id'];
    final clientId = given is String && _clientId.hasMatch(given)
        ? given
        : 'zp${_hex(12)}';
    await _insert(
      kind: OutboxKind.taskCreate,
      target: 'tasks',
      payload: {...body, 'client_id': clientId},
      idempotency: clientId,
    );
    _kick();
    return clientId;
  }

  /// Queues a personal edit with `if_rev` = the [ifRev] the screen showed.
  Future<String> editTask(
    int id,
    Map<String, Object?> changes, {
    required int ifRev,
  }) async {
    final op = await _insert(
      kind: OutboxKind.taskPatch,
      target: 't$id',
      payload: {...changes, 'if_rev': ifRev},
      idempotency: 'if_rev:$ifRev',
    );
    _kick();
    return op;
  }

  /// Queues a task action (`tick`, `untick`, `done`, …). [heldRev] is the
  /// `rev` the screen showed; after a lost answer a newer `rev` plus the
  /// action in the task's activity means it landed. `undo` is refused:
  /// it needs the 5-minute window and is sent online only.
  Future<String> taskAction(
    int id,
    String action, {
    Map<String, Object?> extra = const {},
    required int heldRev,
  }) async {
    if (action == 'undo') {
      throw ArgumentError.value(action, 'action', 'undo is never queued');
    }
    final op = await _insert(
      kind: OutboxKind.taskAction,
      target: 't$id',
      payload: {...extra, 'action': action},
      idempotency: 'rev:$heldRev',
    );
    _kick();
    return op;
  }

  /// Queues a line in a task's thread (T5). [heldRev] is the `rev` the
  /// screen showed: a thread line moves the task's `rev` by one, so a later
  /// queued edit of the same task follows it.
  Future<String> sayOnTask(int id, String body, {int? heldRev}) async {
    final op = await _insert(
      kind: OutboxKind.taskLine,
      target: 't$id',
      payload: {'body': body},
      idempotency: heldRev == null ? null : 'rev:$heldRev',
    );
    _kick();
    return op;
  }

  /// A failed op tries again now, with a new 24-hour window.
  Future<void> retry(String opId) async {
    final row = await _op(opId);
    if (row == null) return;
    final now = _nowMs();
    await store.transaction(() async {
      await (store.db.update(
        store.db.outbox,
      )..where((t) => t.opId.equals(opId))).write(
        OutboxCompanion(
          // Sent at least once: it may have landed, so read first.
          state: Value(
            row.state != OutboxState.failed
                ? row.state
                : row.attempts > 0
                ? OutboxState.unsure
                : OutboxState.ready,
          ),
          attempts: const Value(0),
          nextTryAt: Value(now),
          createdAt: Value(now),
          lastError: const Value(null),
        ),
      );
      final ref = row.idempotency;
      if (ref != null) await store.setPendingState(ref, 'sending');
    });
    _kick();
  }

  /// Takes back an op that has not gone out yet (an Undo on a queued Done,
  /// a1c #10). True when it was removed; false once it may be on its way
  /// (`unsure`), already sent, or failed: the server copy then decides.
  Future<bool> cancelUnsent(String opId) async {
    final gone =
        await (store.db.delete(store.db.outbox)..where(
              (t) =>
                  t.opId.equals(opId) &
                  t.state.equals(OutboxState.ready) &
                  // A dropped POST may have landed: not ours to take back.
                  (t.lastError.isNull() |
                      t.lastError.like('$droppedMark@%').not()),
            ))
            .go();
    return gone > 0;
  }

  /// Drops an op (and its bubble).
  Future<void> discard(String opId) async {
    final row = await _op(opId);
    if (row == null) return;
    await store.transaction(() async {
      await _delete(opId);
      if (row.kind == OutboxKind.chatLine || row.kind == OutboxKind.adminLine) {
        final ref = row.idempotency;
        if (ref != null) await store.removePendingLine(ref);
      }
    });
  }

  Future<List<OutboxRow>> ops() => (store.db.select(
    store.db.outbox,
  )..orderBy([(t) => OrderingTerm.asc(t.seq)])).get();

  Stream<List<OutboxRow>> watch() => (store.db.select(
    store.db.outbox,
  )..orderBy([(t) => OrderingTerm.asc(t.seq)])).watch();

  /// When the next op is due (local ms), or null with nothing waiting.
  Future<int?> nextDueAt() async {
    final rows =
        await (store.db.select(store.db.outbox)
              ..where((t) => t.state.isNotIn([OutboxState.failed]))
              ..orderBy([(t) => OrderingTerm.asc(t.nextTryAt)])
              ..limit(1))
            .get();
    return rows.isEmpty ? null : rows.first.nextTryAt;
  }

  // --- sending -------------------------------------------------------------

  void _kick() {
    if (autoRun) unawaited(run());
  }

  /// Sends every op that is due. One run at a time; a call during a run
  /// makes it go round once more.
  Future<void> run() {
    if (_disposed) return Future<void>.value();
    final current = _running;
    if (current != null) {
      _again = true;
      return current;
    }
    _timer?.cancel();
    final next = _runLoop();
    _running = next;
    return next.whenComplete(() {
      _running = null;
      if (autoRun && !_disposed) unawaited(_schedule());
    });
  }

  Future<void> _schedule() async {
    final int? due;
    try {
      due = await nextDueAt();
    } on Object catch (e, st) {
      onError?.call(e, st); // the store closed (sign-out)
      return;
    }
    if (due == null || _disposed || _running != null) return;
    final wait = Duration(milliseconds: max(due - _nowMs(), 0));
    _timer?.cancel();
    _timer = Timer(wait, () => unawaited(run()));
  }

  Future<void> _runLoop() async {
    do {
      _again = false;
      try {
        await _pass();
      } on Object catch (e, st) {
        // The store went away under the run (sign-out wipe): stop quietly.
        onError?.call(e, st);
        return;
      }
    } while (_again && !_disposed);
  }

  Future<void> _pass() async {
    final now = _nowMs();
    final rows = await ops();
    final blocked = <String>{};
    for (final row in rows) {
      // Signed out while this pass ran: nothing more goes out under the old
      // session (a1b #18).
      if (_disposed) return;
      if (row.state == OutboxState.failed) {
        if (_ordered(row)) blocked.add(row.target);
        continue;
      }
      if (_ordered(row) && blocked.contains(row.target)) continue;
      if (row.nextTryAt > now) {
        if (_ordered(row)) blocked.add(row.target);
        continue;
      }
      // The row as it is now: an earlier op in this pass may have moved its
      // `if_rev`.
      final fresh = await _op(row.opId);
      if (fresh == null) continue; // confirmed by a live echo meanwhile
      final outcome = await _send(fresh, now);
      if (outcome == _Outcome.stop) return;
      if (outcome == _Outcome.kept && _ordered(row)) blocked.add(row.target);
    }
  }

  /// A chat line (`chat_line` / `admin_line`).
  static bool _isLine(OutboxRow row) =>
      row.kind == OutboxKind.chatLine || row.kind == OutboxKind.adminLine;

  /// An op on one existing task (`t<id>`).
  static bool _onTask(OutboxRow row) =>
      row.kind == OutboxKind.taskPatch ||
      row.kind == OutboxKind.taskAction ||
      row.kind == OutboxKind.taskLine;

  /// Chat lines keep their order inside one conversation, and ops on one
  /// task keep theirs (a1b #4).
  static bool _ordered(OutboxRow row) => _isLine(row) || _onTask(row);

  bool _serverDedupes() {
    try {
      return chatRefDedupe?.call() ?? false;
    } on Object {
      return false;
    }
  }

  Future<_Outcome> _send(OutboxRow row, int now) async {
    var wasUnsure = row.state == OutboxState.unsure;
    final dropped = droppedAt(row);
    if (!wasUnsure && dropped != null) {
      // An earlier POST may have landed. The server repeats it only inside
      // its window and only while it still de-duplicates: else read first.
      if (!_serverDedupes() || now - dropped > dedupeWindow.inMilliseconds) {
        wasUnsure = true;
      }
    }
    final attempts = row.attempts + 1;
    if (now - row.createdAt > giveUpAfter.inMilliseconds) {
      await _fail(row, 'not sent for 24 hours');
      return _Outcome.kept;
    }
    // Written before the request: a kill while it is out reads first.
    final held = await _update(
      row.opId,
      OutboxCompanion(
        state: const Value(OutboxState.unsure),
        attempts: Value(attempts),
      ),
    );
    // Cancelled (an Undo while it was still queued): never sent (a1c #10).
    if (held == 0) return _Outcome.done;
    final payload = _payload(row);
    if (wasUnsure) {
      // Read before retrying (§6.4). Any failure of the read keeps the op
      // `unsure`, so the next run reads again instead of sending blind
      // (a1b #2).
      final bool landed;
      try {
        landed = await _landed(row, payload);
      } on ApiError catch (e, st) {
        return _onError(row, e, st, attempts, now, reading: true);
      } on Object catch (e, st) {
        onError?.call(e, st);
        await _later(row, OutboxState.unsure, attempts, now, 'read failed');
        return _Outcome.kept;
      }
      if (landed) {
        await _delete(row.opId);
        return _Outcome.done;
      }
      if (_disposed) return _Outcome.stop;
    }
    try {
      await _deliver(row, payload);
      return _Outcome.done;
    } on ApiError catch (e, st) {
      return _onError(row, e, st, attempts, now);
    } on Object catch (e, st) {
      onError?.call(e, st);
      await _later(row, OutboxState.unsure, attempts, now, 'error');
      return _Outcome.kept;
    }
  }

  Future<void> _deliver(OutboxRow row, Map<String, Object?> payload) async {
    switch (row.kind) {
      case OutboxKind.chatLine:
      case OutboxKind.adminLine:
        final json = await chat.send(row.target, _wire(payload));
        await store.transaction(() async {
          if (chat.isAdmin(row.target)) {
            await store.putAdminLine(row.target, json);
          } else {
            await store.putChatLine(row.target, json);
          }
          final lineId = json['id'];
          if (lineId is num) {
            await store.raiseOutboxFloor(row.target, lineId.toInt());
          }
          final ref = row.idempotency;
          if (ref != null) await store.removePendingLine(ref);
          await _delete(row.opId);
        });
      case OutboxKind.taskCreate:
        final json = await tasks.createJson(payload);
        await store.transaction(() async {
          await store.putTask(json);
          await _delete(row.opId);
        });
      case OutboxKind.taskPatch:
        final json = await tasks.editJson(_taskId(row), payload);
        await store.transaction(() async {
          await store.putTask(json);
          await _rebase(row, from: _int(payload['if_rev']), to: _rev(json));
          await _delete(row.opId);
        });
      case OutboxKind.taskAction:
        final json = await tasks.actionJson(_taskId(row), payload);
        await store.transaction(() async {
          await store.putTask(json);
          await _rebase(row, from: _heldRev(row), to: _rev(json));
          await _delete(row.opId);
        });
      case OutboxKind.taskLine:
        final id = _taskId(row);
        final json = await tasks.sayJson(id, payload);
        await store.transaction(() async {
          await store.putTaskLine(id, json);
          final lineId = json['id'];
          if (lineId is num) {
            await store.raiseOutboxFloor(row.target, lineId.toInt());
          }
          // A thread line moves the task's `rev` by one (F-16 `chat_changed`).
          final held = _heldRev(row);
          await _rebase(row, from: held, to: held == null ? null : held + 1);
          await _delete(row.opId);
        });
      default:
        await _delete(row.opId); // a kind this build doesn't know
    }
  }

  /// After an own op on a task landed at `rev` [to]: later queued edits of
  /// that task made from the same view ([from]) now carry `if_rev` [to], so
  /// they do not 409 against this member's own change (a1b #4, #17).
  Future<void> _rebase(OutboxRow row, {int? from, int? to}) async {
    if (from == null || to == null || to <= from) return;
    final later =
        await (store.db.select(store.db.outbox)..where(
              (t) =>
                  t.target.equals(row.target) &
                  t.kind.equals(OutboxKind.taskPatch) &
                  t.seq.isBiggerThanValue(row.seq),
            ))
            .get();
    for (final op in later) {
      final payload = _payload(op);
      if (_int(payload['if_rev']) != from) continue;
      await _update(
        op.opId,
        OutboxCompanion(
          payloadJson: Value(jsonEncode({...payload, 'if_rev': to})),
          idempotency: Value('if_rev:$to'),
        ),
      );
    }
  }

  /// Most pages read back when looking for a line whose answer was lost.
  static const int maxReadPages = 10;

  /// After a lost answer: did the op land? (§6.4 "read before retrying")
  Future<bool> _landed(OutboxRow row, Map<String, Object?> payload) async {
    switch (row.kind) {
      case OutboxKind.chatLine:
      case OutboxKind.adminLine:
        return _lineLanded(row, payload);
      case OutboxKind.taskPatch:
        final json = await tasks.getJson(_taskId(row));
        await store.putTask(json);
        final ifRev = _int(payload['if_rev']);
        final rev = _rev(json);
        if (ifRev == null || rev == null || rev <= ifRev) return false;
        // Every field this edit set reads back as sent: it landed (else a
        // resend would 409 against this member's own change).
        for (final entry in payload.entries) {
          if (entry.key == 'if_rev') continue;
          if (jsonEncode(json[entry.key]) != jsonEncode(entry.value)) {
            return false;
          }
        }
        await _rebase(row, from: ifRev, to: rev);
        return true;
      case OutboxKind.taskAction:
        final json = await tasks.getJson(_taskId(row));
        await store.putTask(json);
        final heldRev = _heldRev(row);
        final rev = _rev(json);
        if (heldRev != null && (rev == null || rev <= heldRev)) return false;
        final action = '${payload['action']}';
        // `my_undo` is the caller's own latest undoable action.
        final undo = json['my_undo'];
        if (undo is Map<String, Object?> &&
            (activityWords[action] ?? {action}).contains(undo['action'])) {
          await _rebase(row, from: heldRev, to: rev);
          return true;
        }
        final me = _selfIn(json) ?? await selfMemberId?.call();
        // Unknown self: no way to tell this member's row from a
        // teammate's, so it counts as not landed (a1b #15).
        if (me == null) return false;
        final landed = actionLanded(
          json,
          action: action,
          payload: payload,
          me: me,
          since: (row.createdAt - clockSkew.inMilliseconds) * 1000,
        );
        if (landed) await _rebase(row, from: heldRev, to: rev);
        return landed;
      case OutboxKind.taskLine:
        final id = _taskId(row);
        final me = await selfMemberId?.call();
        if (me == null) return false;
        final floor = await store.outboxFloor(row.target);
        final since = (row.createdAt - clockSkew.inMilliseconds) * 1000;
        final body = '${payload['body'] ?? ''}'.trim();
        TaskChatLine? found;
        for (final line in await tasks.chat(
          id,
          after: floor > 0 ? floor : null,
        )) {
          final at = line.at?.toUtc().microsecondsSinceEpoch ?? 0;
          final by = line.by;
          if (line.id <= floor || by == null) continue;
          if (by.kind != 'member' || by.memberId != me) continue;
          if (at < since || line.body.trim() != body) continue;
          if (found == null || line.id > found.id) found = line;
        }
        if (found == null) return false;
        await store.transaction(() async {
          await store.raiseOutboxFloor(row.target, found!.id);
          final held = _heldRev(row);
          await _rebase(row, from: held, to: held == null ? null : held + 1);
        });
        return true;
      default:
        // A create (client_id) is safe to send again.
        return false;
    }
  }

  /// A chat line whose answer was lost: is it in the thread? It is when a
  /// line echoes its `client_ref`; else when this member's own line with
  /// the same text arrived after it was made and after the last line an
  /// earlier op of this chat matched (each server line answers one op
  /// only). Pages back until lines are older than that (a1b #5, #16).
  Future<bool> _lineLanded(OutboxRow row, Map<String, Object?> payload) async {
    final ref = row.idempotency;
    final admin = chat.isAdmin(row.target);
    final pending = ref == null ? null : await store.pendingLine(ref);
    // The bubble's time: a retry never moves it, so the window still covers
    // a line that landed before the retry.
    final madeAt = pending?.createdAt ?? row.createdAt * 1000;
    final since = madeAt - clockSkew.inMicroseconds;
    final floor = await store.outboxFloor(row.target);
    // Team chat: own lines are known by member id; without it only an
    // echoed client_ref counts. Admin chat: every `member` line is ours.
    final me = admin ? null : await selfMemberId?.call();
    final body = '${payload['body'] ?? ''}'.trim();
    Map<String, Object?>? exact;
    Map<String, Object?>? best;
    var bestId = 0;
    int? before;
    // Pages go back in time: the first page with a match holds the newest.
    for (var n = 0; n < maxReadPages && exact == null && best == null; n++) {
      final page = await chat.lines(row.target, before: before);
      if (page.isEmpty) break;
      int? lowestId;
      var lowestAt = 0;
      for (final line in page) {
        final id = _int(line['id']);
        if (id == null) continue;
        final at = microsOf(admin ? line['created_at'] : line['at']) ?? 0;
        if (lowestId == null || id < lowestId) {
          lowestId = id;
          lowestAt = at;
        }
        if (id <= floor) continue;
        final echoed = line['client_ref'];
        if (echoed is String && echoed.isNotEmpty) {
          if (echoed == ref) {
            exact = line;
            break;
          }
          continue; // another op's line
        }
        final mine = admin
            ? line['sender'] == 'member'
            : me != null && _byMe(line['by'], me);
        if (!mine || at < since) continue;
        if ('${line['body'] ?? ''}'.trim() != body) continue;
        if (!_sameFile(payload, line['file'])) continue;
        if (id > bestId) {
          best = line;
          bestId = id;
        }
      }
      if (lowestId == null || lowestId <= floor || lowestAt < since) break;
      before = lowestId;
    }
    final line = exact ?? best;
    if (line == null) return false;
    await store.transaction(() async {
      if (admin) {
        await store.putAdminLine(row.target, line);
      } else {
        await store.putChatLine(row.target, line);
      }
      final id = _int(line['id']);
      if (id != null) await store.raiseOutboxFloor(row.target, id);
      if (ref != null) await store.removePendingLine(ref);
    });
    return true;
  }

  /// Payload keys kept on the phone only.
  static const String _localFileName = '_file_name';
  static const String _localFileSize = '_file_size';

  /// The payload as the server takes it (no phone-only keys).
  static Map<String, Object?> _wire(Map<String, Object?> payload) =>
      payload.containsKey(_localFileName) || payload.containsKey(_localFileSize)
      ? ({...payload}
          ..remove(_localFileName)
          ..remove(_localFileSize))
      : payload;

  /// A line sent with a file only matches a line holding that file: two
  /// photos sent with no words must not be taken for each other.
  static bool _sameFile(Map<String, Object?> payload, Object? file) {
    final id = payload['file_id'];
    final copied = payload['file_ref'];
    if (id == null && copied == null) return file == null;
    if (file is! Map) return false;
    if (id != null) return file['id'] == id;
    // A Drive ref is copied into a new row: its name and size are what is
    // left. An op queued before they were kept matches any file line.
    final name = payload[_localFileName];
    final size = payload[_localFileSize];
    if (name is String && file['name'] != name) return false;
    if (size is num && (file['size'] as num?)?.toInt() != size.toInt()) {
      return false;
    }
    return true;
  }

  static bool _byMe(Object? by, int me) {
    if (by is! Map<String, Object?> || by['kind'] != 'member') return false;
    final id = by['member_id'];
    return id is num && id.toInt() == me;
  }

  /// The caller's own member id from a Task JSON's `me` block.
  static int? _selfIn(Map<String, Object?> task) {
    final me = task['me'];
    return me is Map<String, Object?> ? _int(me['member_id']) : null;
  }

  /// The activity words the backend logs for a member action
  /// (`work_tasks._member_do`): a tick logs `step_done`, a finish
  /// `finished` (or `done` when it settles the task), and so on.
  static const Map<String, Set<String>> activityWords = {
    'tick': {'step_done'},
    'untick': {'step_undone'},
    'finish': {'finished', 'done'},
    'done': {'done', 'finished'},
    'start': {'started'},
    'accept': {'accepted'},
    'seen': {'seen'},
    'help': {'help'},
    'cantdo': {'cantdo'},
    'note': {'note'},
  };

  /// Did this member's [action] land on [task]? Checked on the state the
  /// action leaves where there is one (a ticked step, this member's
  /// `done_at`), else on this member's own activity row since [since]
  /// (UTC µs). Rows by a teammate never count (a1b #6, #15).
  static bool actionLanded(
    Map<String, Object?> task, {
    required String action,
    required Map<String, Object?> payload,
    required int me,
    required int since,
  }) {
    final stepId = _int(payload['step_id']);
    Map<String, Object?>? step() {
      final steps = task['steps'];
      if (steps is! List<Object?> || stepId == null) return null;
      for (final s in steps) {
        if (s is Map<String, Object?> && _int(s['id']) == stepId) return s;
      }
      return null;
    }

    Map<String, Object?>? person() {
      final people = task['people'];
      if (people is! List<Object?>) return null;
      for (final p in people) {
        if (p is Map<String, Object?> && _int(p['member_id']) == me) return p;
      }
      return null;
    }

    switch (action) {
      case 'tick':
      case 'untick':
        final s = step();
        if (s != null) return (s['done'] == true) == (action == 'tick');
      case 'finish':
      case 'done':
        final p = person();
        if (p != null && p['done_at'] != null) return true;
      case 'seen':
        final p = person();
        if (p != null && p['seen_at'] != null) return true;
    }
    final words = activityWords[action] ?? {action};
    final note = '${payload['note'] ?? ''}'.trim();
    final noteMatters =
        action == 'note' || action == 'help' || action == 'cantdo';
    final activity = task['activity'];
    if (activity is! List<Object?>) return false;
    for (final a in activity) {
      if (a is! Map<String, Object?>) continue;
      if (!words.contains(a['action'])) continue;
      if (a['by'] != 'member' || _int(a['member_id']) != me) continue;
      if ((microsOf(a['at']) ?? 0) < since || a['undone_at'] != null) continue;
      if (noteMatters && '${a['note'] ?? ''}'.trim() != note) continue;
      return true;
    }
    return false;
  }

  Future<_Outcome> _onError(
    OutboxRow row,
    ApiError e,
    StackTrace st,
    int attempts,
    int now, {
    bool reading = false,
  }) async {
    // While reading before a retry nothing may turn the op back to `ready`:
    // only a read decides whether it landed (a1b #2).
    String keep(String state) => reading ? OutboxState.unsure : state;
    switch (e) {
      case NetworkError(:final beforeSend):
        // Only a connection that never opened is surely not on the server;
        // a dropped one may have landed (a1b #3), unless it is a chat line
        // on a server that de-duplicates its `client_ref` (L78(1)): that
        // goes again without a read. Either way the network is gone: stop
        // this pass.
        final resend =
            !beforeSend && !reading && _isLine(row) && _serverDedupes();
        await _later(
          row,
          keep(beforeSend || resend ? OutboxState.ready : OutboxState.unsure),
          attempts,
          now,
          resend ? '$droppedMark@${droppedAt(row) ?? now}' : 'network',
        );
        return _Outcome.stop;
      case ThrottledError(:final retryAfter):
        // 429: refused, nothing applied. Wait what the server asked.
        await _later(
          row,
          keep(OutboxState.ready),
          attempts,
          now,
          'throttled',
          wait: retryAfter,
        );
        return _Outcome.kept;
      case UnauthorizedError():
        // The session is over; the store is wiped with it.
        await _update(
          row.opId,
          OutboxCompanion(state: Value(keep(OutboxState.ready))),
        );
        return _Outcome.stop;
      case ConsentRequiredError():
      case UpdateRequiredError():
        // Kept: the notice step or the update screen comes first.
        await _later(
          row,
          keep(OutboxState.ready),
          attempts - 1,
          now,
          e.code ?? '',
        );
        return _Outcome.stop;
      case ResponseFormatError():
        onError?.call(e, st);
        if (reading) {
          await _later(row, OutboxState.unsure, attempts, now, 'odd answer');
          return _Outcome.kept;
        }
        // It landed but the answer is odd: the next sync brings it.
        await _delete(row.opId);
        return _Outcome.done;
      case HttpStatusError(:final statusCode, :final code):
        if (statusCode >= 500) {
          // Only a create (same client_id) is safe to send blind again.
          final safe = row.kind == OutboxKind.taskCreate;
          await _later(
            row,
            keep(safe ? OutboxState.ready : OutboxState.unsure),
            attempts,
            now,
            'server $statusCode',
          );
          return _Outcome.kept;
        }
        if (!reading &&
            statusCode == 409 &&
            code == 'conflict' &&
            row.kind == OutboxKind.taskPatch) {
          await _conflict(row, e);
          return _Outcome.done;
        }
        await _refused(row, e);
        return _Outcome.kept;
    }
  }

  Future<void> _conflict(OutboxRow row, HttpStatusError e) async {
    final id = _taskId(row);
    final body = e.body;
    final task = body is Map<String, Object?> ? body['task'] : null;
    try {
      if (task is Map<String, Object?>) {
        await store.putTask(task);
      } else {
        await store.putTask(await tasks.getJson(id));
      }
    } on Object catch (err, st) {
      onError?.call(err, st);
    }
    await _delete(row.opId);
    _notice(
      OutboxNotice(
        OutboxNoticeKind.changedElsewhere,
        opId: row.opId,
        taskId: id,
      ),
    );
  }

  /// 4xx for good: a chat line turns into "Tap to retry"; a task op goes,
  /// with the server's sentence.
  Future<void> _refused(OutboxRow row, HttpStatusError e) async {
    if (_isLine(row)) {
      await _fail(row, e.detailOr('refused'));
      return;
    }
    await _delete(row.opId);
    _notice(
      OutboxNotice(
        OutboxNoticeKind.refused,
        opId: row.opId,
        taskId: _onTask(row) ? _taskId(row) : null,
        detail: e.detail,
      ),
    );
  }

  /// Gave up. A chat line stays as "Tap to retry"; a task op is dropped
  /// with the notice (nothing shows a pending task op, so a kept one would
  /// sit in the table for good, a1b #10).
  Future<void> _fail(OutboxRow row, String why) async {
    final line = _isLine(row);
    await store.transaction(() async {
      if (!line) {
        await _delete(row.opId);
        return;
      }
      await _update(
        row.opId,
        OutboxCompanion(
          state: const Value(OutboxState.failed),
          lastError: Value(why),
        ),
      );
      final ref = row.idempotency;
      if (ref != null) await store.setPendingState(ref, 'failed');
    });
    _notice(
      OutboxNotice(
        OutboxNoticeKind.failed,
        opId: row.opId,
        taskId: _onTask(row) ? _taskId(row) : null,
        detail: line
            ? null
            : "Not sent for a day, so that change wasn't saved.",
      ),
    );
  }

  Future<void> _later(
    OutboxRow row,
    String state,
    int attempts,
    int now,
    String why, {
    Duration? wait,
  }) => _update(
    row.opId,
    OutboxCompanion(
      state: Value(state),
      attempts: Value(max(attempts, 0)),
      nextTryAt: Value(now + (wait ?? backoff(attempts)).inMilliseconds),
      // A `ready` line keeps the time of its first dropped POST, so a later
      // failure cannot stretch the no-read window (L78(1)).
      lastError: Value(
        state == OutboxState.ready && droppedAt(row) != null
            ? row.lastError
            : why,
      ),
    ),
  );

  void _notice(OutboxNotice n) {
    if (!_notices.isClosed) _notices.add(n);
  }

  // --- rows ----------------------------------------------------------------

  Future<String> _insert({
    required String kind,
    required String target,
    required Map<String, Object?> payload,
    String? idempotency,
  }) async {
    final id = uuidV4(_random);
    final now = _nowMs();
    await store.transaction(() async {
      final max = store.db.outbox.seq.max();
      final row = await (store.db.selectOnly(
        store.db.outbox,
      )..addColumns([max])).getSingle();
      await store.db
          .into(store.db.outbox)
          .insert(
            OutboxCompanion.insert(
              opId: id,
              seq: (row.read(max) ?? 0) + 1,
              kind: kind,
              target: target,
              payloadJson: jsonEncode(payload),
              idempotency: Value(idempotency),
              nextTryAt: now,
              createdAt: now,
            ),
          );
    });
    return id;
  }

  Future<OutboxRow?> _op(String opId) => (store.db.select(
    store.db.outbox,
  )..where((t) => t.opId.equals(opId))).getSingleOrNull();

  Future<int> _update(String opId, OutboxCompanion values) => (store.db.update(
    store.db.outbox,
  )..where((t) => t.opId.equals(opId))).write(values);

  Future<void> _delete(String opId) => (store.db.delete(
    store.db.outbox,
  )..where((t) => t.opId.equals(opId))).go();

  static Map<String, Object?> _payload(OutboxRow row) {
    final v = jsonDecode(row.payloadJson);
    return v is Map<String, Object?> ? v : const {};
  }

  static int _taskId(OutboxRow row) =>
      int.tryParse(row.target.substring(1)) ?? 0;

  static int? _int(Object? v) => v is num ? v.toInt() : null;

  static int? _rev(Map<String, Object?> task) => _int(task['rev']);

  /// The `rev` the screen showed when an action or thread line was queued.
  static int? _heldRev(OutboxRow row) {
    final key = row.idempotency ?? '';
    return key.startsWith('rev:') ? int.tryParse(key.substring(4)) : null;
  }

  String _hex(int bytes) => [
    for (var i = 0; i < bytes; i++)
      _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();

  static final RegExp _clientId = RegExp(r'^[A-Za-z0-9_-]{8,64}$');

  Future<void> dispose() async {
    _disposed = true;
    _timer?.cancel();
    await _running;
    await _notices.close();
  }
}

enum _Outcome { done, kept, stop }
