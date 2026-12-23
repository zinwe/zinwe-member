import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

import 'task_bits.dart';
import 'tasks_repo.dart';

/// MB10a TaskOpen (app boards TaskOpen-open / -locked): the status pill,
/// "From {owner} · sent …", its checklist (tick / untick through the
/// outbox), Need help (help / can't do with a note) and Mark done (with
/// Undo on its toast), and once done the Undo with its m:ss, or the locked
/// line. Opening an unseen assigned task sends `seen`.
class TaskOpenScreen extends ConsumerStatefulWidget {
  const TaskOpenScreen({
    required this.taskId,
    required this.ownerName,
    this.onBack,
    this.tick = const Duration(seconds: 1),
    this.undoWait = const Duration(seconds: 5),
    super.key,
  });

  final int taskId;
  final String ownerName;
  final VoidCallback? onBack;
  final Duration tick;

  /// How long the toast's Undo waits for a Done on its way.
  final Duration undoWait;

  @override
  ConsumerState<TaskOpenScreen> createState() => _TaskOpenScreenState();
}

class _TaskOpenScreenState extends ConsumerState<TaskOpenScreen> {
  Timer? _clock;
  TasksRepo? _repo;
  Stream<List<Task>>? _tasks;
  int? _self;
  bool _selfKnown = false;
  bool _seenSent = false;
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
        if (mounted) {
          setState(() {
            _self = id;
            _selfKnown = true;
          });
        }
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

  /// `seen` once, the first time an unseen assigned task is shown.
  void _markSeen(TasksRepo repo, Task t) {
    if (_seenSent || !_selfKnown || !unseenByMe(t, _self)) return;
    _seenSent = true;
    unawaited(
      repo.act(t, 'seen').catchError((Object _) {
        _seenSent = false;
      }),
    );
  }

  Future<void> _markDone(TasksRepo repo, Task t) async {
    final opId = await repo.markDone(t);
    if (!mounted) return;
    showZinweUndoToast(
      context,
      word: 'Done',
      onUndo: () => unawaited(_undoQueued(repo, t.id, opId)),
    );
  }

  Future<void> _undoQueued(TasksRepo repo, int id, String opId) async {
    final say = await undoDone(
      repo,
      id,
      owner: widget.ownerName,
      queued: opId,
      wait: widget.undoWait,
    );
    if (say != null && mounted) _say(say);
  }

  Future<void> _needHelp(TasksRepo repo, Task t) async {
    final asked = await showZinweSheet<(String, String)>(
      context: context,
      title: 'Need help',
      builder: (context) => _HelpSheet(ownerName: widget.ownerName),
    );
    if (asked == null || !mounted) return;
    final (action, note) = asked;
    await _run(() async {
      await repo.act(t, action, note: note);
      if (mounted) {
        _say(
          action == 'help'
              ? '${widget.ownerName} will see you need help.'
              : "${widget.ownerName} will see you can't do it.",
        );
      }
    }, "Couldn't send that. Try again.");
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
    _markSeen(repo, t);
    final done = doneForMe(t, _self);
    final left = undoLeft(t, repo.serverNow());
    final canUndo = done && left != null && left > Duration.zero;
    final local = DateTime.now();
    final pills = taskPills(t, local);
    final from = sentLine(t, widget.ownerName, local);
    final canAsk = !done && t.kind == 'assigned' && t.status != 'cancelled';
    return ListView(
      padding: const EdgeInsets.all(ZinweSpacing.screen),
      children: [
        Wrap(
          spacing: ZinweSpacing.x2,
          runSpacing: ZinweSpacing.x2,
          children: [
            KeyedSubtree(
              key: const ValueKey('task-status'),
              child: statusPill(t, doneForMe: done),
            ),
            ...pills,
            ?visibilityPill(t, widget.ownerName),
          ],
        ),
        const SizedBox(height: ZinweSpacing.x3),
        Text(
          t.title,
          style: done ? ZinweType.cardTitleDone : ZinweType.phoneTitle,
        ),
        if (from != null) ...[
          const SizedBox(height: ZinweSpacing.x2),
          Text(
            from,
            key: const ValueKey('task-from'),
            style: ZinweType.small.copyWith(color: ZinweColors.muted),
          ),
        ],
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
          Row(
            children: [
              if (canAsk) ...[
                Expanded(
                  flex: 2,
                  child: OutlinedButton(
                    key: const ValueKey('task-help'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, ZinweSpacing.touchTarget),
                    ),
                    onPressed: _busy
                        ? null
                        : () => unawaited(_needHelp(repo, t)),
                    child: const Text('Need help'),
                  ),
                ),
                const SizedBox(width: ZinweSpacing.x2),
              ],
              Expanded(
                flex: 3,
                child: ZinwePrimaryButton(
                  key: const ValueKey('task-done'),
                  label: 'Mark done',
                  loading: _busy,
                  onPressed: _busy
                      ? null
                      : () => unawaited(
                          _run(
                            () => _markDone(repo, t),
                            "Couldn't mark that done.",
                          ),
                        ),
                ),
              ),
            ],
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

/// Need help: "I need help" or "I can't do this", with a note for the
/// owner (tasks §5 `help` / `cantdo`). Pops `(action, note)`.
class _HelpSheet extends StatefulWidget {
  const _HelpSheet({required this.ownerName});

  final String ownerName;

  @override
  State<_HelpSheet> createState() => _HelpSheetState();
}

class _HelpSheetState extends State<_HelpSheet> {
  final TextEditingController _note = TextEditingController();
  String _action = 'help';

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      SegmentedButton<String>(
        key: const ValueKey('help-kind'),
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: 'help', label: Text('I need help')),
          ButtonSegment(value: 'cantdo', label: Text("I can't do this")),
        ],
        selected: {_action},
        onSelectionChanged: (s) => setState(() => _action = s.first),
      ),
      const SizedBox(height: ZinweSpacing.x3),
      TextField(
        key: const ValueKey('help-note'),
        controller: _note,
        minLines: 2,
        maxLines: 4,
        maxLength: 500,
        decoration: InputDecoration(
          hintText: 'Tell ${widget.ownerName} what is in the way',
          border: const OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: ZinweSpacing.x2),
      ZinwePrimaryButton(
        key: const ValueKey('help-send'),
        label: 'Send',
        onPressed: () => Navigator.of(context).pop((_action, _note.text)),
      ),
    ],
  );
}
