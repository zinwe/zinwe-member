import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

import '../words.dart';
import 'tasks_repo.dart';

/// Time left to undo my done: `my_undo.until − server now` (D1).
Duration? undoLeft(Task t, DateTime serverNow) {
  final until = t.myUndo?.until;
  if (until == null) return null;
  final left = until.difference(serverNow);
  return left.isNegative ? Duration.zero : left;
}

/// The pills of a card: due (late in red tone), High, a checklist count.
List<ZinwePill> taskPills(Task t, DateTime now) {
  final due = t.due;
  final steps = t.steps;
  return [
    if (due != null)
      ZinwePill(
        dueLabel(due.date, due.time, now),
        tone: dueLabel(due.date, due.time, now).startsWith('Late')
            ? ZinwePillTone.danger
            : ZinwePillTone.neutral,
      ),
    if (t.priority == 'high') const ZinwePill('High', tone: ZinwePillTone.warn),
    if (steps.isNotEmpty)
      ZinwePill('${steps.where((s) => s.done).length}/${steps.length}'),
  ];
}

/// "You can undo a Done for 5 minutes. After that only {owner} can reopen
/// it."
String undoFooter(String owner) =>
    'You can undo a Done for 5 minutes. After that only $owner can reopen it.';

/// "Done at 4:31 PM · Undo time is over. Ask {owner} to reopen it."
String lockedLine(DateTime? doneAt, String owner) {
  final at = doneAt == null ? 'Done' : 'Done at ${clockTime(doneAt)}';
  return '$at · Undo time is over. Ask $owner to reopen it.';
}

/// What a failed undo says.
String undoRefused(String owner, {required bool locked}) => locked
    ? 'Undo time is over. Ask $owner to reopen it.'
    : "Couldn't undo. Try again.";

/// My row in `people[]`, if any.
TaskPerson? myPart(Task t, int? self) {
  if (self == null) return null;
  for (final p in t.people) {
    if (p.memberId == self) return p;
  }
  return null;
}

/// An assigned task I have not opened yet: my `seen_at` is empty, or with
/// no row for me the task is still `sent`.
bool unseenByMe(Task t, int? self) {
  if (t.kind != 'assigned') return false;
  final mine = myPart(t, self);
  return mine == null ? t.status == 'sent' : mine.seenAt == null;
}

/// The open card's line (board Tasks-myTasks): "From {owner}", with
/// " · new" until I open it. Personal tasks have none.
String? fromLine(Task t, int? self, String owner) {
  if (t.kind != 'assigned') return null;
  return unseenByMe(t, self) ? 'From $owner · new' : 'From $owner';
}

/// "Done 11:40 AM" today, "Done yesterday", else "Done 12 Dec".
String doneWhen(DateTime? at, DateTime now) {
  if (at == null) return 'Done';
  final t = at.toLocal();
  final n = now.toLocal();
  final days = DateTime(
    n.year,
    n.month,
    n.day,
  ).difference(DateTime(t.year, t.month, t.day)).inDays;
  if (days <= 0) return 'Done ${clockTime(t)}';
  if (days == 1) return 'Done yesterday';
  return 'Done ${listTime(t, n)}';
}

/// The done card's line (board Tasks-myTasks): "Done 11:40 AM · waiting
/// for {owner}'s OK" while in `review`, "· approved by {owner}" once
/// approved; a personal task just "Done yesterday".
String doneLine(Task t, DateTime? at, String owner, DateTime now) {
  final when = doneWhen(at, now);
  if (t.kind != 'assigned') return when;
  return switch (t.status) {
    'review' => "$when · waiting for $owner's OK",
    'approved' => '$when · approved by $owner',
    'cancelled' => '$when · cancelled',
    _ => when,
  };
}

/// The status pill on TaskOpen (board TaskOpen-open: "In progress").
ZinwePill statusPill(Task t, {required bool doneForMe}) {
  final (String label, ZinwePillTone tone) = switch (t.status) {
    'sent' => ('New', ZinwePillTone.warn),
    'seen' || 'accepted' || 'todo' => ('To do', ZinwePillTone.neutral),
    'progress' => ('In progress', ZinwePillTone.warn),
    'help' => ('Asked for help', ZinwePillTone.warn),
    'cantdo' => ("Can't do", ZinwePillTone.danger),
    'review' => ('Waiting for OK', ZinwePillTone.ok),
    'approved' => ('Approved', ZinwePillTone.ok),
    'cancelled' => ('Cancelled', ZinwePillTone.neutral),
    'done' => ('Done', ZinwePillTone.ok),
    _ =>
      doneForMe ? ('Done', ZinwePillTone.ok) : ('Open', ZinwePillTone.neutral),
  };
  // My part is done on a team task still open for the others.
  if (doneForMe && !{'review', 'approved', 'done'}.contains(t.status)) {
    return const ZinwePill('Done', tone: ZinwePillTone.ok);
  }
  return ZinwePill(label, tone: tone);
}

/// "From {owner} · sent today, 9:10 AM" (board TaskOpen-open).
String? sentLine(Task t, String owner, DateTime now) {
  if (t.kind != 'assigned') return null;
  final at = t.createdAt;
  if (at == null) return 'From $owner';
  final day = dayLabel(at, now).toLowerCase();
  final d = day.startsWith('today') || day.startsWith('yesterday')
      ? day
      : dayLabel(at, now);
  return 'From $owner · sent $d, ${clockTime(at)}';
}

/// The privacy pill of a personal task (board Tasks-personal).
ZinwePill? visibilityPill(Task t, String owner) => switch (t.visibility) {
  'private' => const ZinwePill('Private'),
  'owner_can_read' => ZinwePill('$owner can see', tone: ZinwePillTone.warn),
  _ => null,
};

/// The Personal tab's note (board Tasks-personal).
String privateNote(String owner) =>
    'Personal tasks you add now are private. Only you see them, $owner '
    'does not.';

/// How long an Undo waits for a Done already on its way to come back.
const Duration taskUndoWait = Duration(seconds: 5);

/// The toast's Undo after a Done (D1, a1c #10): a Done still in the outbox
/// is taken back and nothing reaches the server; one on its way is undone
/// with the `my_undo` it comes back with. Gives the sentence to show, or
/// null when it was undone.
Future<String?> undoDone(
  TasksRepo repo,
  int id, {
  required String owner,
  String? queued,
  Duration wait = taskUndoWait,
}) async {
  if (queued != null && await repo.cancelQueued(queued)) return null;
  Task? task;
  try {
    task = await repo
        .watchTasks()
        .map((all) => all.where((t) => t.id == id).firstOrNull)
        .firstWhere((t) => t == null || t.myUndo != null)
        .timeout(wait);
  } on Object {
    task = null;
  }
  if (task == null || task.myUndo == null) {
    return 'Hold on: the Done is still being sent.';
  }
  final r = await repo.undo(task);
  return r == UndoOutcome.undone
      ? null
      : undoRefused(owner, locked: r == UndoOutcome.locked);
}
