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
    OutboxNoticeKind.failed => "Couldn't send. Tap to retry.",
  };
}

/// Writes made offline, kept in drift until the server has them (§6.4).
///
/// * Chat lines go out in order per conversation and retry with the same
///   `client_ref` (V8 makes a repeat safe; until the server stores it, a
///   line whose answer was lost is first looked for in the thread).
/// * Task create retries with the same `client_id` (tasks §6.5; L20).
/// * Personal edits send `if_rev`; 409 `conflict` reloads the task and says
///   "Changed on another device".
/// * Task actions and task thread lines are not idempotent: after a lost
///   answer the task (or its thread) is read first, and the op is dropped
///   when it already landed.
/// * `undo` is never queued (it needs the 5-minute window).
/// * Backoff 2, 4, 8 … 60 s; a 429 waits its `retry_after`; after 24 hours
///   an op is `failed`. 401 stops (the session ends and the store is wiped);
///   403 `consent_required` and 426 stop and keep every op.
/// * An op is marked `unsure` before it goes out, so an app killed while a
///   request was in flight reads first after the restart.
final class Outbox {
  Outbox({
    required this.store,
    required this.chat,
    required this.tasks,
    this.selfMemberId,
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
  Future<String> sendLine(
    String convKey,
    String body, {
    int? replyTo,
    String via = '',
  }) async {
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

  /// Queues a line in a task's thread (T5).
  Future<String> sayOnTask(int id, String body) async {
    final op = await _insert(
      kind: OutboxKind.taskLine,
      target: 't$id',
      payload: {'body': body},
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
          state: Value(
            row.state == OutboxState.failed ? OutboxState.ready : row.state,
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
    } while (_again);
  }

  Future<void> _pass() async {
    final now = _nowMs();
    final rows = await ops();
    final blocked = <String>{};
    for (final row in rows) {
      if (row.state == OutboxState.failed) {
        if (_ordered(row)) blocked.add(row.target);
        continue;
      }
      if (_ordered(row) && blocked.contains(row.target)) continue;
      if (row.nextTryAt > now) {
        if (_ordered(row)) blocked.add(row.target);
        continue;
      }
      final outcome = await _send(row, now);
      if (outcome == _Outcome.stop) return;
      if (outcome == _Outcome.kept && _ordered(row)) blocked.add(row.target);
    }
  }

  /// Chat lines keep their order inside one conversation.
  static bool _ordered(OutboxRow row) =>
      row.kind == OutboxKind.chatLine || row.kind == OutboxKind.adminLine;

  Future<_Outcome> _send(OutboxRow row, int now) async {
    final wasUnsure = row.state == OutboxState.unsure;
    final attempts = row.attempts + 1;
    if (now - row.createdAt > giveUpAfter.inMilliseconds) {
      await _fail(row, 'not sent for 24 hours');
      return _Outcome.kept;
    }
    // Written before the request: a kill while it is out reads first.
    await _update(
      row.opId,
      OutboxCompanion(
        state: const Value(OutboxState.unsure),
        attempts: Value(attempts),
      ),
    );
    final payload = _payload(row);
    try {
      if (wasUnsure && await _landed(row, payload)) {
        await _delete(row.opId);
        return _Outcome.done;
      }
      await _deliver(row, payload);
      return _Outcome.done;
    } on ApiError catch (e, st) {
      return _onError(row, e, st, attempts, now);
    } on Object catch (e, st) {
      onError?.call(e, st);
      await _later(row, OutboxState.unsure, attempts, now, '$e');
      return _Outcome.kept;
    }
  }

  Future<void> _deliver(OutboxRow row, Map<String, Object?> payload) async {
    switch (row.kind) {
      case OutboxKind.chatLine:
      case OutboxKind.adminLine:
        final json = await chat.send(row.target, payload);
        await store.transaction(() async {
          if (chat.isAdmin(row.target)) {
            await store.putAdminLine(row.target, json);
          } else {
            await store.putChatLine(row.target, json);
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
          await _delete(row.opId);
        });
      case OutboxKind.taskAction:
        final json = await tasks.actionJson(_taskId(row), payload);
        await store.transaction(() async {
          await store.putTask(json);
          await _delete(row.opId);
        });
      case OutboxKind.taskLine:
        final id = _taskId(row);
        final json = await tasks.sayJson(id, payload);
        await store.transaction(() async {
          await store.putTaskLine(id, json);
          await _delete(row.opId);
        });
      default:
        await _delete(row.opId); // a kind this build doesn't know
    }
  }

  /// After a lost answer: did the op land? (§6.4 "read before retrying")
  Future<bool> _landed(OutboxRow row, Map<String, Object?> payload) async {
    final since = (row.createdAt - clockSkew.inMilliseconds) * 1000;
    switch (row.kind) {
      case OutboxKind.chatLine:
      case OutboxKind.adminLine:
        final ref = row.idempotency;
        final me = await selfMemberId?.call();
        final admin = chat.isAdmin(row.target);
        for (final line in await chat.lines(row.target)) {
          final echoed = line['client_ref'];
          final mine = admin
              ? line['sender'] == 'member'
              : _byMe(line['by'], me);
          final at = microsOf(admin ? line['created_at'] : line['at']) ?? 0;
          if ((echoed is String && echoed == ref) ||
              (mine && at >= since && line['body'] == payload['body'])) {
            await store.transaction(() async {
              if (admin) {
                await store.putAdminLine(row.target, line);
              } else {
                await store.putChatLine(row.target, line);
              }
              if (ref != null) await store.removePendingLine(ref);
            });
            return true;
          }
        }
        return false;
      case OutboxKind.taskAction:
        final json = await tasks.getJson(_taskId(row));
        await store.putTask(json);
        final heldRev = int.tryParse(
          (row.idempotency ?? '').replaceFirst('rev:', ''),
        );
        final rev = json['rev'];
        final moved = heldRev == null || (rev is num && rev.toInt() > heldRev);
        return moved && _actionInActivity(json, '${payload['action']}', since);
      case OutboxKind.taskLine:
        final id = _taskId(row);
        final me = await selfMemberId?.call();
        for (final line in await tasks.chat(id)) {
          final at = line.at?.toUtc().microsecondsSinceEpoch ?? 0;
          final by = line.by;
          final mine =
              by != null &&
              by.kind == 'member' &&
              (me == null || by.memberId == me);
          if (mine && at >= since && line.body == payload['body']) return true;
        }
        return false;
      default:
        // create (client_id) and patch (if_rev) are safe to send again.
        return false;
    }
  }

  static bool _byMe(Object? by, int? me) {
    if (by is! Map<String, Object?> || by['kind'] != 'member') return false;
    final id = by['member_id'];
    return me == null || (id is num && id.toInt() == me);
  }

  static bool _actionInActivity(
    Map<String, Object?> task,
    String action,
    int since,
  ) {
    final undo = task['my_undo'];
    if (undo is Map<String, Object?> && undo['action'] == action) return true;
    final words = action == 'done' ? const {'done', 'finished'} : {action};
    final activity = task['activity'];
    if (activity is! List<Object?>) return false;
    for (final a in activity) {
      if (a is! Map<String, Object?>) continue;
      final at = microsOf(a['at']) ?? 0;
      if (words.contains(a['action']) &&
          at >= since &&
          a['undone_at'] == null) {
        return true;
      }
    }
    return false;
  }

  Future<_Outcome> _onError(
    OutboxRow row,
    ApiError e,
    StackTrace st,
    int attempts,
    int now,
  ) async {
    switch (e) {
      case NetworkError(:final failure):
        // Never reached the server: the op is untouched there.
        final notSent =
            failure == NetworkFailure.offline ||
            failure == NetworkFailure.badCertificate;
        await _later(
          row,
          notSent ? OutboxState.ready : OutboxState.unsure,
          attempts,
          now,
          'network',
        );
        return notSent ? _Outcome.stop : _Outcome.kept;
      case ThrottledError(:final retryAfter):
        // 429: refused, nothing applied. Wait what the server asked.
        await _later(
          row,
          OutboxState.ready,
          attempts,
          now,
          'throttled',
          wait: retryAfter,
        );
        return _Outcome.kept;
      case UnauthorizedError():
        // The session is over; the store is wiped with it.
        await _update(row.opId, const OutboxCompanion(state: Value('ready')));
        return _Outcome.stop;
      case ConsentRequiredError():
      case UpdateRequiredError():
        // Kept: the notice step or the update screen comes first.
        await _later(row, OutboxState.ready, attempts - 1, now, e.code ?? '');
        return _Outcome.stop;
      case ResponseFormatError():
        // It landed but the answer is odd: the next sync brings it.
        onError?.call(e, st);
        await _delete(row.opId);
        return _Outcome.done;
      case HttpStatusError(:final statusCode, :final code):
        if (statusCode >= 500) {
          final safe =
              row.kind == OutboxKind.taskCreate ||
              row.kind == OutboxKind.taskPatch;
          await _later(
            row,
            safe ? OutboxState.ready : OutboxState.unsure,
            attempts,
            now,
            'server $statusCode',
          );
          return _Outcome.kept;
        }
        if (statusCode == 409 &&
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
    if (_ordered(row)) {
      await _fail(row, e.detailOr('refused'));
      return;
    }
    await _delete(row.opId);
    _notice(
      OutboxNotice(
        OutboxNoticeKind.refused,
        opId: row.opId,
        taskId: row.target.startsWith('t') ? _taskId(row) : null,
        detail: e.detail,
      ),
    );
  }

  Future<void> _fail(OutboxRow row, String why) async {
    await store.transaction(() async {
      await _update(
        row.opId,
        OutboxCompanion(
          state: const Value(OutboxState.failed),
          lastError: Value(why),
        ),
      );
      final ref = row.idempotency;
      if (_ordered(row) && ref != null) {
        await store.setPendingState(ref, 'failed');
      }
    });
    _notice(
      OutboxNotice(
        OutboxNoticeKind.failed,
        opId: row.opId,
        taskId: row.target.startsWith('t') ? _taskId(row) : null,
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
      lastError: Value(why),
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

  Future<void> _update(String opId, OutboxCompanion values) => (store.db.update(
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
