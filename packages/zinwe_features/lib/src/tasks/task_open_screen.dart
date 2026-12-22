import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

import 'task_bits.dart';
import 'tasks_repo.dart';

/// MB10a TaskOpen (app boards TaskOpen-open / -locked): the task, its
/// checklist (tick / untick through the outbox), Mark done, and once done
/// the Undo with its m:ss, or the locked line.
class TaskOpenScreen extends ConsumerStatefulWidget {
  const TaskOpenScreen({
    required this.taskId,
    required this.ownerName,
    this.onBack,
    this.tick = const Duration(seconds: 1),
    super.key,
  });

  final int taskId;
  final String ownerName;
  final VoidCallback? onBack;
  final Duration tick;

  @override
  ConsumerState<TaskOpenScreen> createState() => _TaskOpenScreenState();
}

class _TaskOpenScreenState extends ConsumerState<TaskOpenScreen> {
  Timer? _clock;
  TasksRepo? _repo;
  Stream<List<Task>>? _tasks;
  int? _self;
  bool _busy = false;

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
    unawaited(
      repo.selfId().then((id) {
        if (mounted) setState(() => _self = id);
      }),
    );
  }

  void _say(String text) =>
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(text)));

  Future<void> _run(Future<void> Function() f, String failed) async {
    setState(() => _busy = true);
    try {
      await f();
    } on Object {
      if (mounted) _say(failed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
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
        leading: widget.onBack == null
            ? null
            : IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Back',
                onPressed: widget.onBack,
              ),
        title: const Text('Task', style: ZinweType.heading),
      ),
      body: repo == null
          ? const ZinweLoadingState()
          : StreamBuilder<List<Task>>(
              stream: _tasks,
              builder: (context, snap) {
                if (snap.hasError) return const ZinweErrorState();
                final all = snap.data;
                if (all == null) return const ZinweLoadingState();
                final t = all.where((t) => t.id == widget.taskId).firstOrNull;
                if (t == null) {
                  return const ZinweEmptyState(
                    title: 'Task not found',
                    message: 'It may have been removed.',
                    icon: Icons.search_off,
                  );
                }
                return _body(repo, t);
              },
            ),
    );
  }

  Widget _body(TasksRepo repo, Task t) {
    final done = doneForMe(t, _self);
    final left = undoLeft(t, repo.serverNow());
    final canUndo = done && left != null && left > Duration.zero;
    final pills = taskPills(t, DateTime.now());
    return ListView(
      padding: const EdgeInsets.all(ZinweSpacing.screen),
      children: [
        Text(
          t.title,
          style: done ? ZinweType.cardTitleDone : ZinweType.phoneTitle,
        ),
        const SizedBox(height: ZinweSpacing.x3),
        Wrap(
          spacing: ZinweSpacing.x2,
          runSpacing: ZinweSpacing.x2,
          children: [
            ZinwePill(
              done ? 'Done' : 'Open',
              tone: done ? ZinwePillTone.ok : ZinwePillTone.neutral,
            ),
            ...pills,
          ],
        ),
        if (t.note.isNotEmpty) ...[
          const SizedBox(height: ZinweSpacing.x4),
          Text(t.note, style: ZinweType.body),
        ],
        if (t.steps.isNotEmpty) ...[
          const SizedBox(height: ZinweSpacing.x4),
          const ZinweSectionHeader('Checklist'),
          for (final s in t.steps)
            CheckboxListTile(
              key: ValueKey('step-${s.id}'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: ZinweColors.accent,
              value: s.done,
              title: Text(
                s.title,
                style: s.done
                    ? ZinweType.body.copyWith(
                        color: ZinweColors.muted,
                        decoration: TextDecoration.lineThrough,
                      )
                    : ZinweType.body,
              ),
              onChanged: done || _busy
                  ? null
                  : (v) => unawaited(
                      _run(
                        () => repo.tick(t, s, done: v ?? false),
                        "Couldn't save that step.",
                      ),
                    ),
            ),
        ],
        const SizedBox(height: ZinweSpacing.x6),
        if (!done)
          ZinwePrimaryButton(
            key: const ValueKey('task-done'),
            label: 'Mark done',
            loading: _busy,
            onPressed: _busy
                ? null
                : () => unawaited(
                    _run(() async {
                      await repo.markDone(t);
                      if (mounted) {
                        showZinweUndoToast(context, word: 'Done');
                      }
                    }, "Couldn't mark that done."),
                  ),
          )
        else if (canUndo)
          OutlinedButton.icon(
            key: const ValueKey('task-undo'),
            icon: const Icon(Icons.undo),
            label: Text('Undo · ${ZinweTaskCard.countdown(left)}'),
            onPressed: _busy
                ? null
                : () => unawaited(
                    _run(() async {
                      final r = await repo.undo(t);
                      if (r != UndoOutcome.undone && mounted) {
                        _say(
                          undoRefused(
                            widget.ownerName,
                            locked: r == UndoOutcome.locked,
                          ),
                        );
                      }
                    }, "Couldn't undo. Try again."),
                  ),
          )
        else
          Row(
            key: const ValueKey('task-locked'),
            children: [
              const Icon(
                Icons.lock_outline,
                size: 18,
                color: ZinweColors.muted,
              ),
              const SizedBox(width: ZinweSpacing.x2),
              Expanded(
                child: Text(
                  lockedLine(doneAtForMe(t, _self), widget.ownerName),
                  style: ZinweType.small.copyWith(color: ZinweColors.muted),
                ),
              ),
            ],
          ),
      ],
    );
  }
}
