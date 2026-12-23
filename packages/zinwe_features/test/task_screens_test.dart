// MB10a: Tasks, the add-task sheet and TaskOpen against the app boards
// (Tasks-myTasks, Tasks-personal, Tasks-undoWindow, AddTask-filled,
// TaskOpen-open, TaskOpen-locked), D1 undo, D2 / L28 order, L39 Who, and
// the a1c review fixes (#6 #10 #17 #18 #21).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_features/zinwe_features.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

import 'fakes.dart';

void main() {
  final now = DateTime.utc(2026, 12, 22, 10);

  test('D2 / L28 order: open before done; open newest first by created_at '
      'then id; done newest first by when it became done; priority does '
      'not reorder', () {
    final list = memberOrder([
      task(1, priority: 'high'),
      task(2, status: 'done', statusChangedAt: '2026-12-21T09:00:00Z'),
      task(3, created: '2026-12-21T09:00:00Z'),
      task(4, created: '2026-12-21T09:00:00Z'),
      task(5, status: 'approved', statusChangedAt: '2026-12-22T08:00:00Z'),
      task(6, status: 'review', statusChangedAt: '2026-12-20T08:00:00Z'),
    ], 4);
    expect([for (final t in list) t.id], [4, 3, 1, 5, 2, 6]);
  });

  test('the add-task body (T2): Me, due date and time, priority, checklist, '
      'note', () {
    expect(
      const NewTask(
        title: ' Call Lumen ',
        dueDate: '2026-12-23',
        dueTime: '16:00',
        high: true,
        checklist: ['Draft', ' ', 'Send'],
        note: 'Use the new template.',
      ).toJson(),
      {
        'title': 'Call Lumen',
        'who': {'me': true},
        'due': {'date': '2026-12-23', 'time': '16:00'},
        'priority': 'high',
        'checklist': [
          {'title': 'Draft'},
          {'title': 'Send'},
        ],
        'note': 'Use the new template.',
      },
    );
    expect(const NewTask(title: 'x').toJson(), {
      'title': 'x',
      'who': {'me': true},
      'priority': 'normal',
    });
  });

  Future<FakeTasksRepo> openTasks(
    WidgetTester tester,
    FakeTasksRepo repo,
  ) async {
    await tester.pumpWidget(
      host(
        TasksScreen(
          onOpen: (_) {},
          ownerName: 'Vishal',
          tick: const Duration(days: 1),
          undoWait: const Duration(seconds: 1),
        ),
        [tasksRepoProvider.overrideWithValue(repo)],
      ),
    );
    await tester.pumpAndSettle();
    return repo;
  }

  testWidgets('Tasks (a1c #6 #17): "My tasks N / Personal N" tabs and '
      '"+ New task" (no FAB); Open and Done; done lines say who still has '
      'to OK it; the footer names the owner; Undo m:ss undoes', (tester) async {
    final repo = FakeTasksRepo([
      task(1, title: 'Send the GST invoice', kind: 'assigned', status: 'seen'),
      task(
        2,
        title: 'Book the venue',
        kind: 'assigned',
        status: 'review',
        statusChangedAt: '2026-12-22T09:58:00Z',
        undo: {
          'activity_id': 77,
          'action': 'done',
          'until': '2026-12-22T10:03:00Z',
        },
      ),
      task(
        3,
        title: 'Old one',
        kind: 'assigned',
        status: 'approved',
        statusChangedAt: '2026-12-21T09:00:00Z',
      ),
      task(4, title: 'Back up my drafts', visibility: 'private'),
    ], now: now);
    await openTasks(tester, repo);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.byKey(const ValueKey('tasks-add')), findsOneWidget);
    expect(find.text('New task'), findsOneWidget);
    expect(find.text('My tasks 1'), findsOneWidget);
    expect(find.text('Personal 1'), findsOneWidget);
    expect(find.text('OPEN · 1'), findsOneWidget);
    expect(find.text('DONE · 2'), findsOneWidget);
    expect(find.text('Back up my drafts'), findsNothing);
    expect(find.text('From Vishal'), findsOneWidget);
    expect(find.textContaining("· waiting for Vishal's OK"), findsOneWidget);
    expect(find.textContaining('· approved by Vishal'), findsOneWidget);
    expect(
      find.text(
        'You can undo a Done for 5 minutes. After that only Vishal can '
        'reopen it.',
      ),
      findsOneWidget,
    );
    // Undo m:ss from my_undo.until − server now (3 min left).
    expect(find.text('Undo 3:00'), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline), findsWidgets);

    await tester.tap(find.text('Undo 3:00'));
    await tester.pump();
    expect(repo.calls, ['undo 2 77']);
  });

  testWidgets('Tasks Personal tab (board Tasks-personal): the private note '
      'and who can see each task', (tester) async {
    final repo = FakeTasksRepo([
      task(4, title: 'Back up my drafts', visibility: 'private'),
      task(5, title: 'Clean the icons', visibility: 'owner_can_read'),
    ], now: now);
    await openTasks(tester, repo);
    expect(find.text('No tasks yet'), findsOneWidget);
    await tester.tap(find.text('Personal 2'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Personal tasks you add now are private. Only you see them, Vishal '
        'does not.',
      ),
      findsOneWidget,
    );
    expect(find.text('Private'), findsOneWidget);
    expect(find.text('Vishal can see'), findsOneWidget);
    expect(find.textContaining('From '), findsNothing);
  });

  testWidgets('a new assigned task says "From {owner} · new" until I open '
      'it', (tester) async {
    final repo = FakeTasksRepo([
      task(1, title: 'Unseen', kind: 'assigned', status: 'sent'),
      task(
        2,
        title: 'Seen on my row',
        kind: 'assigned',
        status: 'progress',
        people: [
          {'member_id': 4, 'seen_at': '2026-12-21T09:00:00Z'},
        ],
      ),
      task(
        3,
        title: 'Not seen on my row',
        kind: 'assigned',
        status: 'progress',
        people: [
          {'member_id': 4},
        ],
      ),
    ], now: now);
    await openTasks(tester, repo);
    expect(find.text('From Vishal · new'), findsNWidgets(2));
    expect(find.text('From Vishal'), findsOneWidget);
  });

  testWidgets('ticking an open card marks it done and shows "Done · Undo"; '
      'an Undo while the Done is still queued takes it back (a1c #10)', (
    tester,
  ) async {
    final repo = FakeTasksRepo([
      task(1, title: 'Send the GST invoice', kind: 'assigned', status: 'seen'),
    ]);
    await openTasks(tester, repo);
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == 'Mark done',
      ),
    );
    await tester.pump();
    expect(repo.calls, ['done 1']);
    expect(find.text('Done'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(repo.calls, ['done 1', 'cancel op-1']);
    expect(repo.queued, isEmpty);
    expect(find.textContaining('Hold on'), findsNothing);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('an Undo once the Done left waits for its my_undo, then '
      'undoes; with none it says hold on', (tester) async {
    final open = task(
      1,
      title: 'Send the GST invoice',
      kind: 'assigned',
      status: 'seen',
    );
    final repo = FakeTasksRepo([open], now: now)..keepQueued = false;
    await openTasks(tester, repo);
    Future<void> tickAndUndo() async {
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == 'Mark done',
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Undo'));
      await tester.pump();
    }

    await tickAndUndo();
    repo.push([
      task(
        1,
        title: 'Send the GST invoice',
        kind: 'assigned',
        status: 'review',
        statusChangedAt: '2026-12-22T09:59:00Z',
        undo: {'activity_id': 88, 'until': '2026-12-22T10:04:00Z'},
      ),
    ]);
    await tester.pumpAndSettle();
    expect(repo.calls, ['done 1', 'cancel op-1', 'undo 1 88']);

    repo.push([open]);
    await tester.pumpAndSettle();
    repo.calls.clear();
    await tickAndUndo();
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(repo.calls, ['done 1', 'cancel op-1']);
    expect(find.text('Hold on: the Done is still being sent.'), findsOneWidget);
  });

  testWidgets('a refused undo says who can reopen it', (tester) async {
    final repo = FakeTasksRepo([
      task(
        2,
        title: 'Book the venue',
        kind: 'assigned',
        status: 'review',
        statusChangedAt: '2026-12-22T09:58:00Z',
        undo: {'activity_id': 77, 'until': '2026-12-22T10:03:00Z'},
      ),
    ], now: now)..undoAnswer = UndoOutcome.locked;
    await openTasks(tester, repo);
    await tester.tap(find.text('Undo 3:00'));
    await tester.pumpAndSettle();
    expect(
      find.text('Undo time is over. Ask Vishal to reopen it.'),
      findsOneWidget,
    );
  });

  testWidgets('AddTask (a1c #21): "What needs doing?", Me only with "A '
      'personal task. Private: only you see it." (L39); Add task waits for '
      'a title; the task goes to the outbox and the Personal tab shows', (
    tester,
  ) async {
    final repo = FakeTasksRepo([]);
    await openTasks(tester, repo);
    expect(find.text('No tasks yet'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('tasks-add')));
    await tester.pumpAndSettle();
    expect(find.text('What needs doing?'), findsOneWidget);
    expect(find.text('Me'), findsOneWidget);
    expect(
      find.text('A personal task. Private: only you see it.'),
      findsOneWidget,
    );
    expect(
      find.text('To give a task to someone else, ask Vishal.'),
      findsOneWidget,
    );
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Tomorrow'), findsOneWidget);
    expect(find.text('Pick date'), findsOneWidget);
    final save = find.byKey(const ValueKey('add-save'));
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pump();
    expect(repo.created, isEmpty, reason: 'no title yet');

    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('add-title')),
        matching: find.byType(TextField),
      ),
      'Call Lumen',
    );
    await tester.ensureVisible(find.text('High'));
    await tester.tap(find.text('High'));
    await tester.ensureVisible(find.byKey(const ValueKey('add-step')));
    await tester.tap(find.byKey(const ValueKey('add-step')));
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey('add-step-0')), 'Draft');
    await tester.ensureVisible(save);
    await tester.pump();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(repo.created.single.toJson(), {
      'title': 'Call Lumen',
      'who': {'me': true},
      'priority': 'high',
      'checklist': [
        {'title': 'Draft'},
      ],
    });
    expect(find.text('What needs doing?'), findsNothing, reason: 'closed');
    expect(find.text('No personal tasks'), findsOneWidget);
  });

  testWidgets('AddTask: Tomorrow sets the next day; tapping it again clears '
      'it', (tester) async {
    final repo = FakeTasksRepo([]);
    await openTasks(tester, repo);
    await tester.tap(find.byKey(const ValueKey('tasks-add')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('add-title')),
        matching: find.byType(TextField),
      ),
      'Pay rent',
    );
    await tester.tap(find.byKey(const ValueKey('add-tomorrow')));
    await tester.pump();
    expect(find.byKey(const ValueKey('add-time')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('add-today')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('add-today')));
    await tester.pump();
    expect(find.byKey(const ValueKey('add-time')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('add-tomorrow')));
    await tester.pump();
    final save = find.byKey(const ValueKey('add-save'));
    await tester.ensureVisible(save);
    await tester.pump();
    await tester.tap(save);
    await tester.pumpAndSettle();
    final d = DateTime.now().add(const Duration(days: 1));
    final want =
        '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
    expect(repo.created.single.dueDate, want);
  });

  Future<void> openTask(WidgetTester tester, FakeTasksRepo repo) async {
    await tester.pumpWidget(
      host(
        const TaskOpenScreen(
          taskId: 9,
          ownerName: 'Vishal',
          tick: Duration(days: 1),
        ),
        [tasksRepoProvider.overrideWithValue(repo)],
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('TaskOpen (open): checklist ticks through the repo; Mark '
      'done', (tester) async {
    final repo = FakeTasksRepo([
      task(
        9,
        title: 'Send the GST invoice',
        steps: [
          {'id': 51, 'title': 'Draft', 'done': true},
          {'id': 52, 'title': 'Send', 'done': false},
        ],
        due: {'date': '2026-12-22', 'time': '16:00'},
      ),
    ], now: now);
    await openTask(tester, repo);
    expect(find.text('Send the GST invoice'), findsOneWidget);
    expect(find.text('1/2'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('step-52')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('task-done')));
    await tester.pump();
    expect(repo.calls, ['tick 9 52 true', 'done 9']);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('TaskOpen (a1c #18): status pill, "From {owner} · sent …", '
      'seen sent once on open, Need help with a note, Undo on the Mark '
      'done toast takes back the queued Done', (tester) async {
    final repo = FakeTasksRepo([
      task(
        9,
        title: 'Resize the team photos',
        kind: 'assigned',
        status: 'sent',
        created: '2026-12-22T03:40:00Z',
      ),
    ], now: now);
    await openTask(tester, repo);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('task-status')),
        matching: find.text('New'),
      ),
      findsOneWidget,
    );
    final from = tester.widget<Text>(find.byKey(const ValueKey('task-from')));
    expect(from.data, startsWith('From Vishal · sent '));
    expect(repo.calls, ['seen 9']);

    await tester.tap(find.byKey(const ValueKey('task-help')));
    await tester.pumpAndSettle();
    await tester.tap(find.text("I can't do this"));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('help-note')),
      'No access to the drive',
    );
    await tester.tap(find.byKey(const ValueKey('help-send')));
    await tester.pumpAndSettle();
    expect(repo.calls.last, 'cantdo 9 No access to the drive');
    expect(find.text("Vishal will see you can't do it."), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('task-done')));
    await tester.pump();
    expect(repo.calls.last, 'done 9');
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(repo.calls.last, startsWith('cancel op-'));
    expect(repo.queued, isEmpty);
    expect(repo.calls.where((c) => c == 'seen 9'), hasLength(1));
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('TaskOpen: a personal task sends no seen and has no Need help '
      'or From line', (tester) async {
    final repo = FakeTasksRepo([task(9, title: 'Mine')], now: now);
    await openTask(tester, repo);
    expect(find.byKey(const ValueKey('task-help')), findsNothing);
    expect(find.byKey(const ValueKey('task-from')), findsNothing);
    expect(repo.calls, isEmpty);
    expect(find.text('To do'), findsOneWidget);
  });

  testWidgets('TaskOpen (locked): "Done at 4:31 PM · Undo time is over. Ask '
      '{owner} to reopen it."', (tester) async {
    final doneAt = DateTime(2026, 12, 22, 16, 31).toUtc().toIso8601String();
    final repo = FakeTasksRepo([
      task(9, title: 'Book the venue', status: 'done', statusChangedAt: doneAt),
    ], now: now);
    await openTask(tester, repo);
    expect(
      find.text(
        'Done at 4:31 PM · Undo time is over. Ask Vishal to reopen it.',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('task-done')), findsNothing);
  });

  testWidgets('TaskOpen (undo window): Undo · m:ss calls undo', (tester) async {
    final repo = FakeTasksRepo([
      task(
        9,
        title: 'Book the venue',
        status: 'done',
        statusChangedAt: '2026-12-22T09:58:00Z',
        undo: {'activity_id': 77, 'until': '2026-12-22T10:04:59Z'},
      ),
    ], now: now);
    await openTask(tester, repo);
    expect(find.text('Undo · 4:59'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('task-undo')));
    await tester.pumpAndSettle();
    expect(repo.calls, ['undo 9 77']);
  });

  test('done lines and status pills (boards Tasks-myTasks, TaskOpen-open)', () {
    final at = DateTime(2026, 12, 22, 11, 40);
    final today = DateTime(2026, 12, 22, 15);
    expect(doneWhen(at, today), 'Done 11:40 AM');
    expect(doneWhen(DateTime(2026, 12, 21, 9), today), 'Done yesterday');
    expect(doneWhen(null, today), 'Done');
    final review = task(1, kind: 'assigned', status: 'review');
    expect(
      doneLine(review, at, 'Ananya', today),
      "Done 11:40 AM · waiting for Ananya's OK",
    );
    expect(
      doneLine(task(1, kind: 'assigned', status: 'approved'), at, 'A', today),
      'Done 11:40 AM · approved by A',
    );
    expect(doneLine(task(1, status: 'done'), at, 'A', today), 'Done 11:40 AM');
    expect(
      statusPill(
        task(1, kind: 'assigned', status: 'progress'),
        doneForMe: false,
      ).label,
      'In progress',
    );
    expect(
      statusPill(
        task(1, kind: 'assigned', status: 'cantdo'),
        doneForMe: false,
      ).label,
      "Can't do",
    );
    expect(
      statusPill(
        task(1, kind: 'assigned', status: 'progress'),
        doneForMe: true,
      ).label,
      'Done',
    );
  });

  test('words: due pills and list times', () {
    final today = DateTime(2026, 12, 22, 9);
    expect(dueLabel('2026-12-22', '16:00', today), 'Today 4:00 PM');
    expect(dueLabel('2026-12-23', null, today), 'Tomorrow');
    expect(dueLabel('2026-12-20', null, today), 'Late · 20 Dec');
    expect(ZinweTaskCard.countdown(const Duration(seconds: 299)), '4:59');
  });
}
