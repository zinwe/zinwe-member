import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

import '../words.dart';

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
