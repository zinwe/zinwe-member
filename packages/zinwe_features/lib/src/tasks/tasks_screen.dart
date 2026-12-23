import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

import 'add_task_sheet.dart';
import 'task_bits.dart';
import 'tasks_repo.dart';

/// MB10a Tasks (app boards Tasks-myTasks / -personal / -undoWindow): the
/// "My tasks N / Personal N" tabs and "+ New task"; open before done,
/// newest first (D2, L28); tick a card → "Done · Undo" for 3 s (an Undo
/// while the Done is still queued takes it back), then an Undo button with
/// the m:ss left on the done card (D1).
class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({
    required this.onOpen,
    required this.ownerName,
    this.onDayBoard,
    this.tick = const Duration(seconds: 1),
    this.undoWait = const Duration(seconds: 5),
    super.key,
  });

  final void Function(int taskId) onOpen;

  /// The owner's first name: "only {owner} can reopen it".
  final String ownerName;

  /// Opens the Day board (MB10b); null hides the button.
  final VoidCallback? onDayBoard;

  /// How often undo countdowns redraw.
  final Duration tick;

  /// How long an Undo waits for a Done already on its way to come back.
  final Duration undoWait;

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  Timer? _clock;
  TasksRepo? _repo;
  Stream<List<Task>>? _tasks;
  Stream<Set<int>>? _pending;
  int? _self;

  /// The Personal tab (board Tasks-personal); else My tasks.
  bool _personal = false;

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
    final String opId;
    try {
      opId = await repo.markDone(t);
    } on Object {
      _say("Couldn't mark that done.");
      return;
    }
    if (!mounted) return;
    showZinweUndoToast(
      context,
      word: 'Done',
      onUndo: () => unawaited(_undo(repo, t.id, queued: opId)),
    );
  }

  Future<void> _undo(TasksRepo repo, int id, {String? queued}) async {
    final say = await undoDone(
      repo,
      id,
      owner: widget.ownerName,
      queued: queued,
      wait: widget.undoWait,
    );
    if (say != null) _say(say);
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _add(TasksRepo repo) async {
    final added = await showAddTaskSheet(
      context,
      repo: repo,
      ownerName: widget.ownerName,
    );
    // A member's new task is always personal (L39): show it.
    if (added == true && mounted) setState(() => _personal = true);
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
        actions: [
          if (widget.onDayBoard != null)
            IconButton(
              key: const ValueKey('tasks-day-board'),
              icon: const Icon(Icons.view_week_outlined),
              tooltip: 'Day board',
              onPressed: widget.onDayBoard,
            ),
        ],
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
                  return _page(repo, tasks, pendingSnap.data ?? const {});
                },
              ),
            ),
    );
  }

  Widget _page(TasksRepo repo, List<Task> all, Set<int> pending) {
    final mine = [
      for (final t in all)
        if (t.kind != 'personal') t,
    ];
    final personal = [
      for (final t in all)
        if (t.kind == 'personal') t,
    ];
    int openOf(List<Task> l) => l.where((t) => !doneForMe(t, _self)).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            ZinweSpacing.screen,
            ZinweSpacing.x2,
            ZinweSpacing.screen,
            ZinweSpacing.x2,
          ),
          child: Row(
            children: [
              Expanded(
                child: SegmentedButton<bool>(
                  key: const ValueKey('tasks-tabs'),
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: false,
                      label: Text(
                        'My tasks ${openOf(mine)}',
                        key: const ValueKey('tasks-tab-mine'),
                      ),
                    ),
                    ButtonSegment(
                      value: true,
                      label: Text(
                        'Personal ${openOf(personal)}',
                        key: const ValueKey('tasks-tab-personal'),
                      ),
                    ),
                  ],
                  selected: {_personal},
                  onSelectionChanged: (s) =>
                      setState(() => _personal = s.first),
                ),
              ),
              const SizedBox(width: ZinweSpacing.x2),
              FilledButton.icon(
                key: const ValueKey('tasks-add'),
                style: FilledButton.styleFrom(
                  backgroundColor: ZinweColors.accent,
                  foregroundColor: ZinweColors.ink,
                  minimumSize: const Size(0, ZinweSpacing.touchTarget),
                ),
                icon: const Icon(Icons.add),
                label: const Text('New task'),
                onPressed: () => unawaited(_add(repo)),
              ),
            ],
          ),
        ),
        Expanded(child: _list(repo, _personal ? personal : mine, pending)),
      ],
    );
  }

  Widget _list(TasksRepo repo, List<Task> all, Set<int> pending) {
    final banner = _personal
        ? Padding(
            key: const ValueKey('tasks-private-note'),
            padding: const EdgeInsets.only(bottom: ZinweSpacing.x2),
            child: Container(
              padding: const EdgeInsets.all(ZinweSpacing.x3),
              decoration: BoxDecoration(
                color: ZinweColors.surface2,
                borderRadius: BorderRadius.circular(ZinweRadii.control),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.lock_outline,
                    size: 18,
                    color: ZinweColors.ink2,
                  ),
                  const SizedBox(width: ZinweSpacing.x2),
                  Expanded(
                    child: Text(
                      privateNote(widget.ownerName),
                      style: ZinweType.small,
                    ),
                  ),
                ],
              ),
            ),
          )
        : null;
    if (all.isEmpty) {
      return ListView(
        padding: const EdgeInsets.symmetric(horizontal: ZinweSpacing.screen),
        children: [
          ?banner,
          _personal
              ? const ZinweEmptyState(
                  title: 'No personal tasks',
                  message: 'Tap New task to add one for yourself.',
                  icon: Icons.check_circle_outline,
                )
              : const ZinweEmptyState(
                  title: 'No tasks yet',
                  message: 'Tasks given to you show here.',
                  icon: Icons.check_circle_outline,
                ),
        ],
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
        ?banner,
        ZinweSectionHeader('Open', count: open.length),
        for (final t in open)
          Padding(
            key: ValueKey('task-${t.id}'),
            padding: const EdgeInsets.only(bottom: ZinweSpacing.x2),
            child: ZinweTaskCard(
              title: t.title,
              pills: [
                ...taskPills(t, local),
                ?visibilityPill(t, widget.ownerName),
              ],
              subtitle: fromLine(t, _self, widget.ownerName),
              pending: pending.contains(t.id),
              onCheck: () => unawaited(_done(repo, t)),
              onTap: () => widget.onOpen(t.id),
            ),
          ),
        if (done.isNotEmpty) ZinweSectionHeader('Done', count: done.length),
        for (final t in done) _doneCard(repo, t, now, local, pending),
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

  Widget _doneCard(
    TasksRepo repo,
    Task t,
    DateTime now,
    DateTime local,
    Set<int> pending,
  ) {
    final left = undoLeft(t, now);
    final canUndo = left != null && left > Duration.zero;
    return Padding(
      key: ValueKey('task-${t.id}'),
      padding: const EdgeInsets.only(bottom: ZinweSpacing.x2),
      child: ZinweTaskCard(
        title: t.title,
        done: true,
        subtitle: doneLine(t, doneAtForMe(t, _self), widget.ownerName, local),
        pending: pending.contains(t.id),
        undoLeft: canUndo ? left : null,
        onUndo: canUndo ? () => unawaited(_undo(repo, t.id)) : null,
        locked: !canUndo,
        onTap: () => widget.onOpen(t.id),
      ),
    );
  }
}
