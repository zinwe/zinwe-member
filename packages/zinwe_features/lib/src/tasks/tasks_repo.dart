import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_core/zinwe_core.dart';

/// A new task from the one add-task sheet (T2, tasks §5): for a member,
/// always for "Me" (L39).
@immutable
final class NewTask {
  const NewTask({
    required this.title,
    this.dueDate,
    this.dueTime,
    this.high = false,
    this.checklist = const [],
    this.note = '',
    this.attachmentRefs = const [],
  });

  final String title;

  /// `2026-12-22`.
  final String? dueDate;

  /// `16:00`; only with [dueDate].
  final String? dueTime;
  final bool high;
  final List<String> checklist;
  final String note;

  /// Drive files already shared in the company (F9 ids), attached as
  /// copies (`attachment_refs`, v18 §3.8). A new personal task can't take
  /// an upload from a phone (DR7), so these are the only files it gets.
  final List<String> attachmentRefs;

  Map<String, Object?> toJson() => {
    'title': title.trim(),
    'who': {'me': true},
    if (dueDate != null) 'due': {'date': dueDate, 'time': dueTime},
    'priority': high ? 'high' : 'normal',
    if (checklist.isNotEmpty)
      'checklist': [
        for (final s in checklist)
          if (s.trim().isNotEmpty) {'title': s.trim()},
      ],
    if (note.trim().isNotEmpty) 'note': note.trim(),
    if (attachmentRefs.isNotEmpty) 'attachment_refs': attachmentRefs,
  };
}

/// How an Undo ended (D1, tasks §5 409 codes).
enum UndoOutcome { undone, locked, conflict, failed }

/// The member actions [TasksRepo.act] queues (tasks §5).
const Set<String> memberActions = {'seen', 'help', 'cantdo'};

/// What the task screens read and do. The app gets [StoreTasksRepo]; tests
/// give a fake.
abstract interface class TasksRepo {
  Stream<List<Task>> watchTasks();

  /// Tasks with a change still in the outbox (a small clock on the card).
  Stream<Set<int>> watchPending();

  /// This member's id (which `people[]` row is mine).
  Future<int?> selfId();

  /// The server's clock (undo countdowns count from `my_undo.until`).
  DateTime serverNow();

  /// Queued: done for a member's own part. Gives the outbox op id, so an
  /// Undo while it is still queued can take it back ([cancelQueued]).
  Future<String> markDone(Task task);
  Future<void> tick(Task task, TaskStep step, {required bool done});

  /// Takes back a queued op that has not gone out yet (a1c #10). False
  /// once it may be on its way: the server copy then carries `my_undo`.
  Future<bool> cancelQueued(String opId);

  /// Queued member actions on an assigned task (tasks §5): `seen` when it
  /// is opened, `help` / `cantdo` with a [note].
  Future<void> act(Task task, String action, {String note = ''});

  /// Never queued (it needs the 5-minute window).
  Future<UndoOutcome> undo(Task task);
  Future<void> create(NewTask task);

  /// T4 with a Drive file already shared in the company (a copy is
  /// attached). Online only.
  Future<void> attachDriveFile(Task task, String fileRef);

  /// T4 DELETE: takes the member's own file off the task. Online only.
  Future<void> detach(Task task, String fileId);

  /// T1 `view=day`: the Day board (open tasks and the ones done today, each
  /// with its `board`).
  Future<List<Task>> dayBoard();

  /// T3: moves a tile between Today and Next, after [afterId] (null =
  /// first). The due date never changes (L37).
  Future<void> place(Task task, String lane, {int? afterId});
}

final tasksRepoProvider = Provider<TasksRepo?>((ref) {
  final store = ref.watch(localStoreProvider);
  final outbox = ref.watch(outboxProvider);
  if (store == null || outbox == null) return null;
  return StoreTasksRepo(
    store: store,
    outbox: outbox,
    api: ref.watch(tasksApiProvider),
    live: ref.watch(liveClientProvider),
  );
});

/// Done for this member (tasks §6.1): review / approved / cancelled / done,
/// or my own `people[].done_at` on a team task.
bool doneForMe(Task t, int? self) {
  const done = {'review', 'approved', 'cancelled', 'done'};
  if (done.contains(t.status)) return true;
  if (self == null) return false;
  for (final p in t.people) {
    if (p.memberId == self && p.doneAt != null) return true;
  }
  return false;
}

/// When it became done for me: my `done_at`, else `status_changed_at`.
DateTime? doneAtForMe(Task t, int? self) {
  for (final p in t.people) {
    if (p.memberId == self && p.doneAt != null) return p.doneAt;
  }
  return t.statusChangedAt ?? t.updatedAt;
}

/// D2 / L28 (tasks §6.1): open before done; open newest first by
/// `created_at` then id; done by the time it became done, newest first.
/// Priority does not reorder.
List<Task> memberOrder(List<Task> tasks, int? self) {
  int newest(DateTime? a, DateTime? b) {
    if (a == null && b == null) return 0;
    if (a == null) return 1;
    if (b == null) return -1;
    return b.compareTo(a);
  }

  return [...tasks]..sort((a, b) {
    final ad = doneForMe(a, self);
    final bd = doneForMe(b, self);
    if (ad != bd) return ad ? 1 : -1;
    final byTime = ad
        ? newest(doneAtForMe(a, self), doneAtForMe(b, self))
        : newest(a.createdAt, b.createdAt);
    return byTime != 0 ? byTime : b.id.compareTo(a.id);
  });
}

/// [TasksRepo] over the offline store (MB5a) and outbox (MB5b).
final class StoreTasksRepo implements TasksRepo {
  StoreTasksRepo({
    required this.store,
    required this.outbox,
    required this.api,
    this.live,
  }) {
    unawaited(
      store
          .kvGet(StoreKeys.serverOffsetMs)
          .then((v) => _storedOffsetMs = int.tryParse(v ?? '') ?? 0)
          .catchError((Object _) => 0),
    );
  }

  final LocalStore store;
  final Outbox outbox;
  final TasksApi api;

  /// Null in tests: the stored server offset alone.
  final LiveClient? live;

  /// The offset the last live batch stored (§6.3.3), for when the channel
  /// has no clock yet (live off, first start).
  int _storedOffsetMs = 0;

  @override
  Stream<List<Task>> watchTasks() => store.watchTasks();

  @override
  Stream<Set<int>> watchPending() => outbox.watch().map(
    (ops) => {
      for (final op in ops)
        if (op.target.startsWith('t')) ?int.tryParse(op.target.substring(1)),
    },
  );

  @override
  Future<int?> selfId() async =>
      int.tryParse(await store.kvGet(StoreKeys.selfId) ?? '');

  @override
  DateTime serverNow() {
    final client = live;
    if (client != null && client.clock != null) {
      return DateTime.fromMillisecondsSinceEpoch(client.serverNow());
    }
    return DateTime.now().add(Duration(milliseconds: _storedOffsetMs));
  }

  @override
  Future<String> markDone(Task task) =>
      outbox.taskAction(task.id, 'done', heldRev: task.rev);

  @override
  Future<bool> cancelQueued(String opId) => outbox.cancelUnsent(opId);

  @override
  Future<void> act(Task task, String action, {String note = ''}) {
    if (!memberActions.contains(action)) {
      throw ArgumentError.value(action, 'action');
    }
    return outbox.taskAction(
      task.id,
      action,
      extra: {if (note.trim().isNotEmpty) 'note': note.trim()},
      heldRev: task.rev,
    );
  }

  @override
  Future<void> tick(Task task, TaskStep step, {required bool done}) =>
      outbox.taskAction(
        task.id,
        done ? 'tick' : 'untick',
        extra: {'step_id': step.id},
        heldRev: task.rev,
      );

  @override
  Future<UndoOutcome> undo(Task task) async {
    final undo = task.myUndo;
    if (undo == null) return UndoOutcome.locked;
    try {
      final json = await api.actionJson(task.id, {
        'action': 'undo',
        'undo_of': undo.activityId,
      });
      await store.putTask(json);
      return UndoOutcome.undone;
    } on HttpStatusError catch (e) {
      if (e.statusCode == 409) {
        return switch (e.code) {
          'undo_locked' => UndoOutcome.locked,
          _ => UndoOutcome.conflict,
        };
      }
      return UndoOutcome.failed;
    } on ApiError {
      return UndoOutcome.failed;
    }
  }

  @override
  Future<void> create(NewTask task) => outbox.createTask(task.toJson());

  @override
  Future<void> attachDriveFile(Task task, String fileRef) async {
    final json = await api.attachJson(task.id, fileRef: fileRef);
    await store.putTask(json);
  }

  @override
  Future<void> detach(Task task, String fileId) async {
    final json = await api.detachJson(task.id, fileId);
    await store.putTask(json);
  }

  @override
  Future<List<Task>> dayBoard() async {
    final page = await api.list(view: 'day');
    return page.tasks;
  }

  @override
  Future<void> place(Task task, String lane, {int? afterId}) async {
    await api.place(task.id, lane, afterId: afterId);
  }
}
