import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

import '../files/file_views.dart';
import '../files/files_repo.dart';
import '../words.dart';
import 'tasks_repo.dart';

/// Opens the one add-task sheet (app board AddTask-filled). True once a
/// task was added.
Future<bool?> showAddTaskSheet(
  BuildContext context, {
  required TasksRepo repo,
  required String ownerName,
}) => showZinweSheet<bool>(
  context: context,
  title: 'New task',
  builder: (context) => AddTaskSheet(repo: repo, ownerName: ownerName),
);

/// MB10a AddTask: "What needs doing?", Who (members: Me only, L39, with
/// "A personal task. Private: only you see it."), Today / Tomorrow / Pick
/// date and a time, Normal / High, a checklist and a note. Saved through the outbox, so it
/// works offline.
class AddTaskSheet extends StatefulWidget {
  const AddTaskSheet({required this.repo, required this.ownerName, super.key});

  final TasksRepo repo;
  final String ownerName;

  @override
  State<AddTaskSheet> createState() => _AddTaskSheetState();
}

class _AddTaskSheetState extends State<AddTaskSheet> {
  static const int titleMax = 200;
  final TextEditingController _title = TextEditingController();
  final TextEditingController _note = TextEditingController();
  final List<TextEditingController> _steps = [];
  DateTime? _date;
  TimeOfDay? _time;
  bool _high = false;
  bool _saving = false;

  /// Files already in Google Drive, added by `file_ref` (MB11). A new
  /// personal task can't take files picked on the phone (DR7).
  final List<ChatFile> _files = [];

  Future<void> _addDrive() async {
    final f = await showDriveSearch(context);
    if (f == null || !mounted || _files.any((e) => e.id == f.id)) return;
    setState(() => _files.add(f));
  }

  @override
  void initState() {
    super.initState();
    _title.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    for (final s in _steps) {
      s.dispose();
    }
    super.dispose();
  }

  String? get _dateText => _date == null
      ? null
      : '${_date!.year.toString().padLeft(4, '0')}-'
            '${_date!.month.toString().padLeft(2, '0')}-'
            '${_date!.day.toString().padLeft(2, '0')}';

  String? get _timeText => _time == null || _date == null
      ? null
      : '${_time!.hour.toString().padLeft(2, '0')}:'
            '${_time!.minute.toString().padLeft(2, '0')}';

  static const Duration _oneDay = Duration(days: 1);

  static DateTime _today(DateTime now) =>
      DateTime(now.year, now.month, now.day);

  bool _same(DateTime? a, DateTime b) =>
      a != null && a.year == b.year && a.month == b.month && a.day == b.day;

  /// Today or Tomorrow chose the date (not the picker).
  bool _isQuick(DateTime now) =>
      _same(_date, _today(now)) || _same(_date, _today(now).add(_oneDay));

  Widget _dayChip(String key, String label, DateTime day) => ChoiceChip(
    key: ValueKey(key),
    label: Text(label),
    selected: _same(_date, day),
    showCheckmark: false,
    onSelected: (on) => setState(() {
      _date = on ? day : null;
      if (!on) _time = null;
    }),
  );

  bool get _ok {
    final t = _title.text.trim();
    return t.isNotEmpty && t.length <= titleMax && !_saving;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 17, minute: 0),
    );
    if (picked != null && mounted) setState(() => _time = picked);
  }

  Future<void> _save() async {
    if (!_ok) return;
    setState(() => _saving = true);
    try {
      await widget.repo.create(
        NewTask(
          title: _title.text,
          dueDate: _dateText,
          dueTime: _timeText,
          high: _high,
          checklist: [for (final s in _steps) s.text],
          note: _note.text,
          attachmentRefs: [for (final f in _files) f.id],
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on Object {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(content: Text("Couldn't add the task. Try again.")),
        );
      }
    }
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(
      top: ZinweSpacing.x4,
      bottom: ZinweSpacing.x2,
    ),
    child: Text(text, style: ZinweType.label),
  );

  @override
  Widget build(BuildContext context) {
    final long = _title.text.trim().length > titleMax;
    final now = DateTime.now();
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: ZinweSpacing.x4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          ZinweTextField(
            key: const ValueKey('add-title'),
            label: 'What needs doing?',
            hint: 'Say it in a few words',
            controller: _title,
            autofocus: true,
            textInputAction: TextInputAction.next,
            errorText: long ? 'Keep it under $titleMax characters.' : null,
          ),
          _label('Who'),
          const Align(
            alignment: Alignment.centerLeft,
            child: ZinwePill('Me', tone: ZinwePillTone.warn),
          ),
          const SizedBox(height: ZinweSpacing.x2),
          Row(
            key: const ValueKey('add-private'),
            children: [
              const Icon(
                Icons.lock_outline,
                size: 16,
                color: ZinweColors.muted,
              ),
              const SizedBox(width: ZinweSpacing.x2),
              Expanded(
                child: Text(
                  'A personal task. Private: only you see it.',
                  style: ZinweType.small.copyWith(color: ZinweColors.muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: ZinweSpacing.x1),
          Text(
            'To give a task to someone else, ask ${widget.ownerName}.',
            key: const ValueKey('add-who-hint'),
            style: ZinweType.small.copyWith(color: ZinweColors.muted),
          ),
          _label('Due'),
          Wrap(
            spacing: ZinweSpacing.x2,
            runSpacing: ZinweSpacing.x2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _dayChip('add-today', 'Today', _today(now)),
              _dayChip('add-tomorrow', 'Tomorrow', _today(now).add(_oneDay)),
              ChoiceChip(
                key: const ValueKey('add-date'),
                label: Text(
                  _date == null || _isQuick(now)
                      ? 'Pick date'
                      : dueLabel(_dateText!, null, now),
                ),
                selected: _date != null && !_isQuick(now),
                showCheckmark: false,
                onSelected: (_) => unawaited(_pickDate()),
              ),
              if (_date != null)
                ActionChip(
                  key: const ValueKey('add-time'),
                  avatar: const Icon(Icons.schedule, size: 18),
                  label: Text(
                    _time == null ? 'Add a time' : _time!.format(context),
                  ),
                  onPressed: () => unawaited(_pickTime()),
                ),
              if (_date != null)
                IconButton(
                  key: const ValueKey('add-no-date'),
                  tooltip: 'No due date',
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => setState(() {
                    _date = null;
                    _time = null;
                  }),
                ),
            ],
          ),
          _label('Priority'),
          SegmentedButton<bool>(
            key: const ValueKey('add-priority'),
            segments: const [
              ButtonSegment(value: false, label: Text('Normal')),
              ButtonSegment(value: true, label: Text('High')),
            ],
            selected: {_high},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _high = s.first),
          ),
          _label('Checklist'),
          for (var i = 0; i < _steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: ZinweSpacing.x2),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_box_outline_blank,
                    size: 20,
                    color: ZinweColors.muted,
                  ),
                  const SizedBox(width: ZinweSpacing.x2),
                  Expanded(
                    child: TextField(
                      key: ValueKey('add-step-$i'),
                      controller: _steps[i],
                      decoration: const InputDecoration(
                        hintText: 'A step',
                        isDense: true,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Remove step',
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () =>
                        setState(() => _steps.removeAt(i).dispose()),
                  ),
                ],
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const ValueKey('add-step'),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add a step'),
              onPressed: () =>
                  setState(() => _steps.add(TextEditingController())),
            ),
          ),
          _label('Note'),
          TextField(
            key: const ValueKey('add-note'),
            controller: _note,
            minLines: 2,
            maxLines: 5,
            maxLength: 1000,
            decoration: const InputDecoration(
              hintText: 'Anything to remember',
              border: OutlineInputBorder(),
            ),
          ),
          _label('Attachments · optional'),
          for (final f in _files)
            Padding(
              key: ValueKey('add-file-${f.id}'),
              padding: const EdgeInsets.only(bottom: ZinweSpacing.x2),
              child: ZinweFileCard(
                name: f.name,
                kind: f.kind,
                subtitle: '${fileSize(f.size)} · on Google Drive',
                onRemove: () => setState(() => _files.remove(f)),
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            // Drive picks follow files_send, as in the chat (v20 §1.1).
            child: Consumer(
              builder: (context, ref, _) => TextButton.icon(
                key: const ValueKey('add-drive'),
                icon: const Icon(Icons.add_to_drive_outlined, size: 18),
                label: const Text('Add from Google Drive'),
                onPressed:
                    _saving || ref.watch(filesSendProvider) != FilesSend.drive
                    ? null
                    : () => unawaited(_addDrive()),
              ),
            ),
          ),
          const SizedBox(height: ZinweSpacing.x2),
          ZinwePrimaryButton(
            key: const ValueKey('add-save'),
            label: 'Add task',
            loading: _saving,
            onPressed: _ok ? () => unawaited(_save()) : null,
          ),
        ],
      ),
    );
  }
}
