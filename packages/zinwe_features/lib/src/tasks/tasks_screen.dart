import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

import 'add_task_sheet.dart';
import 'task_bits.dart';
import 'tasks_repo.dart';

/// MB10a Tasks (app boards Tasks-myTasks / -undoWindow): open before done,
/// newest first (D2, L28); tick a card → "Done · Undo" for 3 s, then an
/// Undo button with the m:ss left on the done card (D1).
class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({
    required this.onOpen,
    required this.ownerName,
    this.tick = const Duration(seconds: 1),
    super.key,
  });

  final void Function(int taskId) onOpen;

  /// The owner's first name: "only {owner} can reopen it".
  final String ownerName;

  /// How often undo countdowns redraw.
  final Duration tick;

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  Timer? _clock;
  TasksRepo? _repo;
  Stream<List<Task>>? _tasks;
  Stream<Set<int>>? _pending;
  int? _self;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(widget.tick, (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  void _bind(TasksRepo repo) {
    if (identical(repo, _repo)) return;
    _repo = repo;
    _tasks = repo.watchTasks();
    _pending = repo.watchPending();
    unawaited(
      repo.selfId().then((id) {
        if (mounted) setState(() => _self = id);
      }),
    );
  }

  Future<void> _done(TasksRepo repo, Task t) async {
    try {
      await repo.markDone(t);
    } on Object {
      _say("Couldn't mark that done.");
      return;
    }
    if (!mounted) return;
    showZinweUndoToast(
      context,
      word: 'Done',
      onUndo: () => unawaited(_undo(repo, t.id)),
    );
  }

  Future<void> _undo(TasksRepo repo, int id) async {
    // The done must have landed first: its `my_undo` names what to undo.
    final latest = await repo.watchTasks().first;
    final task = latest.where((t) => t.id == id).firstOrNull;
    if (task == null || task.myUndo == null) {
      _say('Hold on: the Done is still being sent.');
      return;
    }
    final r = await repo.undo(task);
    if (r != UndoOutcome.undone) {
      _say(undoRefused(widget.ownerName, locked: r == UndoOutcome.locked));
    }
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(tasksRepoProvider);
    if (repo != null) _bind(repo);
    return Scaffold(
      backgroundColor: ZinweColors.surface,
      appBar: AppBar(
        backgroundColor: ZinweColors.surface,
        elevation: 0,
        title: const Text('Tasks', style: ZinweType.pageTitle),
      ),
      floatingActionButton: repo == null
          ? null
          : FloatingActionButton.extended(
              key: const ValueKey('tasks-add'),
              backgroundColor: ZinweColors.accent,
              foregroundColor: ZinweColors.surface,
              icon: const Icon(Icons.add),
              label: const Text('Add task'),
              onPressed: () => unawaited(
                showAddTaskSheet(
                  context,
                  repo: repo,
                  ownerName: widget.ownerName,
                ),
              ),
            ),
      body: repo == null
          ? const ZinweLoadingState()
          : StreamBuilder<Set<int>>(
              stream: _pending,
              builder: (context, pendingSnap) => StreamBuilder<List<Task>>(
                stream: _tasks,
                builder: (context, snap) {
                  if (snap.hasError) return const ZinweErrorState();
                  final tasks = snap.data;
                  if (tasks == null) return const ZinweLoadingState();
                  return _list(repo, tasks, pendingSnap.data ?? const {});
                },
              ),
            ),
    );
  }

  Widget _list(TasksRepo repo, List<Task> all, Set<int> pending) {
    if (all.isEmpty) {
      return const ZinweEmptyState(
        title: 'No tasks yet',
        message: 'Tasks given to you and your own show here.',
        icon: Icons.check_circle_outline,
      );
    }
    final ordered = memberOrder(all, _self);
    final open = ordered.where((t) => !doneForMe(t, _self)).toList();
    final done = ordered.where((t) => doneForMe(t, _self)).toList();
    final now = repo.serverNow();
    final local = DateTime.now();
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        ZinweSpacing.screen,
        0,
        ZinweSpacing.screen,
        96,
      ),
      children: [
        ZinweSectionHeader('Open', count: open.length),
        for (final t in open)
          Padding(
            key: ValueKey('task-${t.id}'),
            padding: const EdgeInsets.only(bottom: ZinweSpacing.x2),
            child: ZinweTaskCard(
              title: t.title,
              pills: taskPills(t, local),
              subtitle: t.kind == 'personal' ? 'My task' : t.memberName,
              pending: pending.contains(t.id),
              onCheck: () => unawaited(_done(repo, t)),
              onTap: () => widget.onOpen(t.id),
            ),
          ),
        if (done.isNotEmpty) ZinweSectionHeader('Done', count: done.length),
        for (final t in done) _doneCard(repo, t, now, pending),
        Padding(
          padding: const EdgeInsets.only(top: ZinweSpacing.x4),
          child: Text(
            undoFooter(widget.ownerName),
            key: const ValueKey('tasks-footer'),
            style: ZinweType.small.copyWith(color: ZinweColors.muted),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }

  Widget _doneCard(TasksRepo repo, Task t, DateTime now, Set<int> pending) {
    final left = undoLeft(t, now);
    final canUndo = left != null && left > Duration.zero;
    return Padding(
      key: ValueKey('task-${t.id}'),
      padding: const EdgeInsets.only(bottom: ZinweSpacing.x2),
      child: ZinweTaskCard(
        title: t.title,
        done: true,
        pending: pending.contains(t.id),
        undoLeft: canUndo ? left : null,
        onUndo: canUndo ? () => unawaited(_undo(repo, t.id)) : null,
        locked: !canUndo,
        onTap: () => widget.onOpen(t.id),
      ),
    );
  }
}
