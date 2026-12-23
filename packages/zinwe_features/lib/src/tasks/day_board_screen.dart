import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

import '../words.dart';
import 'task_bits.dart';
import 'tasks_repo.dart';

/// The three Day board lanes (tasks §6.3).
const List<String> dayLanes = ['today', 'next', 'done'];

/// The lane a tile sits in: the server's `board.lane` (T1 `view=day`), else
/// done for me → done, due today or late → today, else next.
String laneOf(Task t, int? self, DateTime now) {
  final lane = t.board?.lane ?? '';
  if (dayLanes.contains(lane)) return lane;
  if (doneForMe(t, self)) return 'done';
  final date = t.due?.date;
  if (date != null) {
    final d = DateTime.tryParse(date);
    final today = DateTime(now.year, now.month, now.day);
    if (d != null && !DateTime(d.year, d.month, d.day).isAfter(today)) {
      return 'today';
    }
  }
  return 'next';
}

/// The tile's status line (biz Day board boards).
String dayStatus(Task t, String owner) {
  final total = t.steps.length;
  final ticked = t.steps.where((s) => s.done).length;
  return switch (t.status) {
    'review' => "Waiting for $owner's OK",
    'help' => 'Asked for help',
    'cantdo' => "Can't do it",
    'approved' || 'done' => 'Done',
    'cancelled' => 'Cancelled',
    _ when total > 0 && ticked > 0 && ticked < total =>
      'Checklist · $ticked of $total done',
    'progress' => 'In progress',
    _ => 'Not started',
  };
}

Color _dot(Task t) => switch (t.status) {
  'help' || 'cantdo' => ZinweColors.danger,
  'review' => ZinweColors.accent,
  'progress' => ZinweColors.warn,
  'approved' || 'done' => ZinweColors.ok,
  _ => ZinweColors.faint,
};

/// MB10b Day board (TASK-05, biz boards dayboard*; the member's own board):
/// Today / Next / Done with counts, two tiles a row. Hold a tile, then tap a
/// lane to move it (L37: the due date never changes); screen readers get
/// a Move action on each tile. Moving to Done marks it done; out of Done
/// undoes it inside the window.
class DayBoardScreen extends ConsumerStatefulWidget {
  const DayBoardScreen({
    required this.ownerName,
    this.onOpen,
    this.onBack,
    this.now,
    super.key,
  });

  final String ownerName;
  final ValueChanged<int>? onOpen;
  final VoidCallback? onBack;
  final DateTime Function()? now;

  @override
  ConsumerState<DayBoardScreen> createState() => _DayBoardScreenState();
}

class _DayBoardScreenState extends ConsumerState<DayBoardScreen> {
  TasksRepo? _repo;
  List<Task>? _tasks;
  bool _failed = false;
  int? _self;
  int _lane = 0;
  Task? _held;
  bool _moving = false;

  void _bind(TasksRepo repo) {
    if (identical(repo, _repo)) return;
    _repo = repo;
    unawaited(
      repo.selfId().then((id) {
        if (mounted) setState(() => _self = id);
      }),
    );
    unawaited(_load());
  }

  Future<void> _load() async {
    final repo = _repo;
    if (repo == null) return;
    try {
      final tasks = await repo.dayBoard();
      if (mounted) {
        setState(() {
          _tasks = tasks;
          _failed = false;
        });
      }
    } on Object {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _say(String text) =>
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(text)));

  Future<void> _move(Task t, String to) async {
    final repo = _repo;
    if (repo == null || _moving) return;
    final now = (widget.now ?? DateTime.now)();
    final from = laneOf(t, _self, now);
    setState(() {
      _held = null;
      _moving = true;
    });
    try {
      if (from == to) return;
      if (to == 'done') {
        await repo.markDone(t);
        _say('Marked done.');
      } else if (from == 'done') {
        final r = await repo.undo(t);
        if (r != UndoOutcome.undone) {
          _say(undoRefused(widget.ownerName, locked: r == UndoOutcome.locked));
          return;
        }
      } else {
        await repo.place(t, to);
      }
      await _load();
    } on Object {
      _say("Couldn't move that. Try again.");
    } finally {
      if (mounted) setState(() => _moving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(tasksRepoProvider);
    if (repo != null) _bind(repo);
    final now = (widget.now ?? DateTime.now)();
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
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Day board', style: ZinweType.heading),
            Text(_date(now), style: ZinweType.small),
          ],
        ),
      ),
      body: repo == null
          ? const ZinweLoadingState()
          : _failed && _tasks == null
          ? ZinweErrorState(onRetry: () => unawaited(_load()))
          : _tasks == null
          ? const ZinweLoadingState()
          : RefreshIndicator(onRefresh: _load, child: _board(_tasks!, now)),
    );
  }

  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static String _date(DateTime d) =>
      '${_weekdays[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';

  Widget _board(List<Task> all, DateTime now) {
    final by = {for (final l in dayLanes) l: <Task>[]};
    for (final t in all) {
      by[laneOf(t, _self, now)]!.add(t);
    }
    final lane = dayLanes[_lane];
    final tiles = by[lane]!;
    final held = _held;
    return ListView(
      padding: const EdgeInsets.all(ZinweSpacing.x4),
      children: [
        ZinweLaneTabs(
          lanes: [
            ZinweLane('Today', by['today']!.length),
            ZinweLane('Next', by['next']!.length),
            ZinweLane('Done', by['done']!.length),
          ],
          selected: _lane,
          dropping: held != null,
          onSelect: (i) {
            final h = _held;
            if (h != null) {
              unawaited(_move(h, dayLanes[i]));
            } else {
              setState(() => _lane = i);
            }
          },
        ),
        const SizedBox(height: ZinweSpacing.x3),
        if (held != null)
          Container(
            key: const ValueKey('day-holding'),
            padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
            decoration: BoxDecoration(
              color: ZinweColors.accentTint,
              borderRadius: BorderRadius.circular(ZinweRadii.button),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Holding “${held.title}”. Drop it on a lane above, or '
                    'tap a lane.',
                    style: ZinweType.small.copyWith(color: ZinweColors.ink),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  tooltip: 'Stop moving',
                  onPressed: () => setState(() => _held = null),
                ),
              ],
            ),
          )
        else
          Text(switch (lane) {
            'today' => 'Due today or already late. Hold a tile to move it.',
            'next' => 'Everything else that is open. Hold a tile to move it.',
            _ => 'Done today. Hold a tile to move it back.',
          }, style: ZinweType.small),
        const SizedBox(height: ZinweSpacing.x3),
        if (tiles.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: ZinweSpacing.x8),
            child: Text(
              switch (lane) {
                'today' => 'Nothing due today.',
                'next' => 'Nothing else is open.',
                _ => 'Nothing done yet today.',
              },
              textAlign: TextAlign.center,
              style: ZinweType.body.copyWith(color: ZinweColors.muted),
            ),
          )
        else
          _grid(tiles, now),
      ],
    );
  }

  Widget _grid(List<Task> tiles, DateTime now) => LayoutBuilder(
    builder: (context, box) {
      final w = (box.maxWidth - ZinweSpacing.x3) / 2;
      return Wrap(
        spacing: ZinweSpacing.x3,
        runSpacing: ZinweSpacing.x3,
        children: [
          for (final t in tiles) SizedBox(width: w, child: _tile(t, now)),
        ],
      );
    },
  );

  Widget _tile(Task t, DateTime now) {
    final due = t.due?.date;
    final label = due == null ? 'No due date' : dueLabel(due, t.due?.time, now);
    final here = laneOf(t, _self, now);
    final who = t.memberName ?? t.people.firstOrNull?.name ?? '';
    return Semantics(
      key: ValueKey('day-${t.id}'),
      customSemanticsActions: {
        for (final l in dayLanes)
          if (l != here)
            CustomSemanticsAction(
              label: 'Move to ${l[0].toUpperCase()}${l.substring(1)}',
            ): () =>
                unawaited(_move(t, l)),
      },
      child: ZinweDayTile(
        due: label,
        late: label.startsWith('Late'),
        dot: _dot(t),
        title: t.title,
        status: dayStatus(t, widget.ownerName),
        initials: who.isEmpty ? null : initialsOf(who),
        held: identical(_held, t) || _held?.id == t.id,
        onTap: _held != null
            ? () => setState(() => _held = null)
            : widget.onOpen == null
            ? null
            : () => widget.onOpen!(t.id),
        onLongPress: _moving ? null : () => setState(() => _held = t),
      ),
    );
  }
}
