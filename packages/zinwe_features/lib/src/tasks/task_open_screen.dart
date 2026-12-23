import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_core/zinwe_core.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

import '../files/file_views.dart';
import '../files/files_repo.dart';
import '../words.dart';
import 'task_bits.dart';
import 'tasks_repo.dart';

/// MB10a TaskOpen (app boards TaskOpen-open / -locked): the status pill,
/// "From {owner} · sent …", its checklist (tick / untick through the
/// outbox), Need help (help / can't do with a note) and Mark done (with
/// Undo on its toast), and once done the Undo with its m:ss, or the locked
/// line. Opening an unseen assigned task sends `seen`.
///
/// MB10b: "Checklist · 2 of 3 done" with who ticked each item and when,
/// "Your turn" on the item this member may tick next (`me.can_tick`);
/// "Attachments · N" with Open (F3–F5), Add (an upload to the company's
/// Drive, or a Drive file already shared) and Remove on the member's own.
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
  Stream<List<UploadJob>>? _uploads;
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
    _uploads = ref.read(filesRepoProvider).watchUploads();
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

  /// Private personal tasks keep files on the PC (DR7).
  static bool _private(Task t) =>
      t.kind == 'personal' && t.visibility != 'owner_can_read';

  Future<void> _addFile(TasksRepo repo, Task t) async {
    final private = _private(t);
    final choice = await showAttachSheet(
      context,
      ref,
      title: 'Add to this task',
      refused: private ? refusalText('private_task') : null,
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case AttachPicked(:final files):
        final up = ref.read(filesRepoProvider);
        for (final f in files) {
          try {
            await up.upload(
              f,
              target: FileTarget.task(t.id),
              privateTask: private,
            );
          } on FileRefusal catch (e) {
            if (mounted) _say(e.message);
            return;
          }
        }
      case AttachDrive(:final file):
        await _run(
          () => repo.attachDriveFile(t, file.id),
          "Couldn't add that file. Try again.",
        );
      case AttachOther():
        break;
    }
  }

  String _ticker(Task t, TaskStep s) {
    final at = s.doneAt;
    final by = s.doneById;
    final name = by == null
        ? null
        : by == _self
        ? 'You'
        : t.people.where((p) => p.memberId == by).firstOrNull?.name ??
              (t.memberId == by ? t.memberName : null) ??
              widget.ownerName;
    if (at == null) return name ?? 'Done';
    final now = DateTime.now();
    final day = dayLabel(at, now);
    final when = day == 'Today' ? clockTime(at) : '$day ${clockTime(at)}';
    return name == null ? when : '$name · $when';
  }

  List<Widget> _checklist(TasksRepo repo, Task t, bool done) {
    final total = t.steps.length;
    final ticked = t.steps.where((s) => s.done).length;
    final me = t.me;
    return [
      const SizedBox(height: ZinweSpacing.x4),
      KeyedSubtree(
        key: const ValueKey('task-checklist'),
        child: ZinweSectionHeader('Checklist · $ticked of $total done'),
      ),
      const SizedBox(height: ZinweSpacing.x1),
      for (final s in t.steps)
        ZinweChecklistRow(
          key: ValueKey('step-${s.id}'),
          title: s.title,
          done: s.done,
          meta: s.done ? _ticker(t, s) : null,
          yourTurn:
              !s.done && t.inOrder && (me?.canTick.contains(s.id) ?? false),
          onTap: done || _busy || !_mayTick(t, s)
              ? null
              : () => unawaited(
                  _run(
                    () => repo.tick(t, s, done: !s.done),
                    "Couldn't save that checklist item.",
                  ),
                ),
        ),
    ];
  }

  /// `me.can_tick` names what this member may tick now; with no `me` (an
  /// older copy) every item is open, as before.
  bool _mayTick(Task t, TaskStep s) {
    final me = t.me;
    if (me == null) return true;
    if (s.done) return s.doneById == null || s.doneById == _self;
    if (me.canTick.isEmpty && !t.inOrder) {
      return s.ownerId == null || s.ownerId == _self;
    }
    return me.canTick.contains(s.id);
  }

  List<Widget> _attachments(TasksRepo repo, Task t, List<UploadJob> jobs) {
    final count = t.attachments.length + jobs.length;
    return [
      const SizedBox(height: ZinweSpacing.x5),
      Row(
        children: [
          Expanded(
            child: KeyedSubtree(
              key: const ValueKey('task-attachments'),
              child: ZinweSectionHeader('Attachments', count: count),
            ),
          ),
          TextButton.icon(
            key: const ValueKey('task-add-file'),
            onPressed: _busy || t.status == 'cancelled'
                ? null
                : () => unawaited(_addFile(repo, t)),
            icon: const Icon(Icons.attach_file, size: 18),
            label: const Text('Add'),
            style: TextButton.styleFrom(
              foregroundColor: ZinweColors.accentText,
              minimumSize: const Size(0, ZinweSpacing.touchTarget),
            ),
          ),
        ],
      ),
      for (final a in t.attachments)
        Padding(
          key: ValueKey('att-${a.file.id}'),
          padding: const EdgeInsets.only(top: ZinweSpacing.x2),
          child: ChatFileTile(
            file: a.file,
            who: a.byMemberId != null && a.byMemberId == _self
                ? 'you'
                : a.addedBy == 'owner'
                ? widget.ownerName
                : t.people
                          .where((p) => p.memberId == a.byMemberId)
                          .firstOrNull
                          ?.name
                          .split(' ')
                          .first ??
                      a.file.sender?.firstName,
            onRemove: a.byMemberId != null && a.byMemberId == _self && !_busy
                ? () => unawaited(
                    _run(
                      () => repo.detach(t, a.file.id),
                      "Couldn't remove that file.",
                    ),
                  )
                : null,
          ),
        ),
      for (final j in jobs)
        Padding(
          key: ValueKey('att-up-${j.id}'),
          padding: const EdgeInsets.only(top: ZinweSpacing.x2),
          child: UploadJobTile(job: j),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(tasksRepoProvider);
    // Kept live while the screen is open, so the attach sheet reads the
    // answer of /me (files_send, company) and not its loading state.
    ref
      ..watch(filesSendProvider)
      ..watch(companyNameProvider);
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
        if (t.steps.isNotEmpty) ..._checklist(repo, t, done),
        StreamBuilder<List<UploadJob>>(
          stream: _uploads,
          builder: (context, snap) {
            final jobs = [
              for (final j in snap.data ?? const <UploadJob>[])
                if (j.convKey == null &&
                    j.target == FileTarget.task(t.id) &&
                    j.phase != UploadPhase.sending)
                  j,
            ];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _attachments(repo, t, jobs),
            );
          },
        ),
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
