// MB10a: Tasks, the add-task sheet and TaskOpen against the app boards
// (Tasks-myTasks, Tasks-undoWindow, AddTask-filled, TaskOpen-open,
// TaskOpen-locked), D1 undo, D2 / L28 order, L39 Who.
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
        ),
        [tasksRepoProvider.overrideWithValue(repo)],
      ),
    );
    await tester.pumpAndSettle();
    return repo;
  }

  testWidgets('Tasks: Open and Done sections, the footer with the owner\'s '
      'name; ticking a card → "Done · Undo" toast; its Undo undoes', (
    tester,
  ) async {
    final repo = FakeTasksRepo([
      task(1, title: 'Send the GST invoice'),
      task(
        2,
        title: 'Book the venue',
        status: 'done',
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
        status: 'done',
        statusChangedAt: '2026-12-21T09:00:00Z',
      ),
    ], now: now);
    await openTasks(tester, repo);
    expect(find.text('OPEN · 1'), findsOneWidget);
    expect(find.text('DONE · 2'), findsOneWidget);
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

  testWidgets('ticking an open card marks it done and shows "Done · Undo"', (
    tester,
  ) async {
    final repo = FakeTasksRepo([task(1, title: 'Send the GST invoice')]);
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
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('a refused undo says who can reopen it', (tester) async {
    final repo = FakeTasksRepo([
      task(
        2,
        title: 'Book the venue',
        status: 'done',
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

  testWidgets('AddTask: Who is Me only with the owner hint (L39); Add task '
      'waits for a title; the task goes to the outbox', (tester) async {
    final repo = FakeTasksRepo([]);
    await openTasks(tester, repo);
    expect(find.text('No tasks yet'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('tasks-add')));
    await tester.pumpAndSettle();
    expect(find.text('New task'), findsOneWidget);
    expect(find.text('Me'), findsOneWidget);
    expect(
      find.text('To give a task to someone else, ask Vishal.'),
      findsOneWidget,
    );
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
    expect(find.text('New task'), findsNothing, reason: 'the sheet closed');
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

  test('words: due pills and list times', () {
    final today = DateTime(2026, 12, 22, 9);
    expect(dueLabel('2026-12-22', '16:00', today), 'Today 4:00 PM');
    expect(dueLabel('2026-12-23', null, today), 'Tomorrow');
    expect(dueLabel('2026-12-20', null, today), 'Late · 20 Dec');
    expect(ZinweTaskCard.countdown(const Duration(seconds: 299)), '4:59');
  });
}
