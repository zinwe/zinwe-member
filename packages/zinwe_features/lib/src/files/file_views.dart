import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_core/zinwe_core.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

import 'files_repo.dart';
import 'voice_note.dart';

void _say(BuildContext context, String text) =>
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(text)));

/// A file on a line or a task (MB10b, F3–F5): Open fetches it through its
/// ticket into the app's cache, then another app opens it (open_filex). A
/// voice note gets the player instead.
class ChatFileTile extends ConsumerStatefulWidget {
  const ChatFileTile({required this.file, this.who, this.onRemove, super.key});

  final ChatFile file;

  /// Who added it, on a task ("you", "Asha").
  final String? who;
  final VoidCallback? onRemove;

  @override
  ConsumerState<ChatFileTile> createState() => _ChatFileTileState();
}

class _ChatFileTileState extends ConsumerState<ChatFileTile> {
  bool _busy = false;
  String? _problem;

  Future<void> _open() async {
    final files = ref.read(filesRepoProvider);
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final path = await files.fetch(widget.file);
      await files.openLocal(path, mime: widget.file.mime);
    } on FileRefusal catch (e) {
      if (mounted) {
        setState(() => _problem = e.gone ? e.message : null);
        if (!e.gone) _say(context, e.message);
      }
    } on Object {
      if (mounted) _say(context, "Couldn't open this file. Try again.");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.file;
    if (f.isVoiceNote) return VoiceNotePlayer(file: f);
    final stopped = !f.available || f.expired;
    final uploading = f.uploading;
    return ZinweFileCard(
      name: f.name,
      kind: f.kind,
      subtitle: fileWhere(f, who: widget.who),
      busy: _busy,
      problem: stopped ? "This file isn't shared any more." : _problem,
      onAction: stopped || uploading || _busy ? null : () => unawaited(_open()),
      onRemove: widget.onRemove,
    );
  }
}

/// A file still on its way to Drive (MB11): the bar, Cancel, and when it
/// stopped, why and Try again.
class UploadJobTile extends ConsumerWidget {
  const UploadJobTile({required this.job, super.key});

  final UploadJob job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final files = ref.read(filesRepoProvider);
    final failed = job.phase == UploadPhase.failed;
    final sending = job.phase == UploadPhase.sending;
    // Waiting after a problem (a timeout, Google busy): it is tried again
    // on its own, and Try again lets the member not wait for that.
    final stuck = job.phase == UploadPhase.waiting && job.problem != null;
    final stopped = failed || stuck;
    return ZinweFileCard(
      name: job.name,
      kind: fileKindOf(job.name, job.mime),
      subtitle: failed
          ? fileSize(job.size)
          : sending
          ? '${fileSize(job.size)} · on Google Drive'
          : '${fileSize(job.size)} · uploading to Google Drive',
      progress: stopped || sending ? null : job.progress,
      problem: stopped ? job.problem : null,
      onCancel: stopped || sending
          ? null
          : () => unawaited(files.cancelUpload(job.id)),
      onRetry: stopped ? () => unawaited(files.retryUpload(job.id)) : null,
      onRemove: stopped ? () => unawaited(files.cancelUpload(job.id)) : null,
    );
  }
}

/// What the attach sheet picked.
sealed class AttachChoice {
  const AttachChoice();
}

/// Files picked on the phone, to upload.
final class AttachPicked extends AttachChoice {
  const AttachPicked(this.files);

  final List<PickedFile> files;
}

/// A Drive file already shared in the company.
final class AttachDrive extends AttachChoice {
  const AttachDrive(this.file);

  final ChatFile file;
}

/// "New task" or "A note".
final class AttachOther extends AttachChoice {
  const AttachOther(this.what);

  final String what;
}

/// The attach sheet "Add to this chat" (app ChatThread board): Camera,
/// Gallery, Files, Google Drive, New task, A note. Camera / Gallery / Files
/// need `files_send = drive` (BE-05) and no DR7 refusal; Google Drive
/// (search) needs `files_send = drive` only (v20 §1.1).
Future<AttachChoice?> showAttachSheet(
  BuildContext context,
  WidgetRef ref, {
  String title = 'Add to this chat',
  bool newTask = false,
  bool note = false,
  String? refused,
}) {
  final send = ref.read(filesSendProvider);
  final company = ref.read(companyNameProvider);
  final drive = send == FilesSend.drive;
  final canUpload = drive && refused == null;
  final picking = ref.read(filePickingProvider);
  return showZinweSheet<AttachChoice>(
    context: context,
    title: title,
    builder: (sheet) {
      Future<void> pick(Future<List<PickedFile>> Function() how) async {
        final nav = Navigator.of(sheet);
        List<PickedFile> files;
        try {
          files = await how();
        } on Object {
          files = const [];
          if (sheet.mounted) _say(sheet, "Couldn't open that. Try again.");
        }
        if (files.isEmpty) return;
        nav.pop(AttachPicked(files));
      }

      final footer = !canUpload
          ? refused ?? 'Add files from the Zinwe app on your PC.'
          : company.isEmpty
          ? 'Photos and files you send go to your company’s Google Drive, so '
                'everyone can open them.'
          : 'Photos and files you send go to $company’s Google Drive, so '
                'everyone can open them.';
      return ZinweAttachGrid(
        footer: footer,
        tiles: [
          ZinweAttachTile(
            key: const ValueKey('attach-camera'),
            icon: Icons.photo_camera_outlined,
            label: 'Camera',
            onTap: canUpload ? () => unawaited(pick(picking.camera)) : null,
          ),
          ZinweAttachTile(
            key: const ValueKey('attach-gallery'),
            icon: Icons.photo_library_outlined,
            label: 'Gallery',
            onTap: canUpload ? () => unawaited(pick(picking.gallery)) : null,
          ),
          ZinweAttachTile(
            key: const ValueKey('attach-files'),
            icon: Icons.folder_outlined,
            label: 'Files',
            onTap: canUpload ? () => unawaited(pick(picking.files)) : null,
          ),
          ZinweAttachTile(
            key: const ValueKey('attach-drive'),
            icon: Icons.add_to_drive_outlined,
            label: 'Google Drive',
            onTap: drive
                ? () async {
                    final nav = Navigator.of(sheet);
                    final file = await showDriveSearch(sheet);
                    if (file != null) nav.pop(AttachDrive(file));
                  }
                : null,
          ),
          ZinweAttachTile(
            key: const ValueKey('attach-task'),
            icon: Icons.task_alt,
            label: 'New task',
            onTap: newTask
                ? () => Navigator.of(sheet).pop(const AttachOther('task'))
                : null,
          ),
          ZinweAttachTile(
            key: const ValueKey('attach-note'),
            icon: Icons.sticky_note_2_outlined,
            label: 'A note',
            onTap: note
                ? () => Navigator.of(sheet).pop(const AttachOther('note'))
                : null,
          ),
        ],
      );
    },
  );
}

/// Google Drive search (F9): files already shared in the company that this
/// member may open. Pops the picked file.
Future<ChatFile?> showDriveSearch(BuildContext context) =>
    showZinweSheet<ChatFile>(
      context: context,
      title: 'Google Drive',
      builder: (_) => const DriveSearchPanel(),
    );

/// The search box and its results; also drawn above the composer for
/// `/drive` (with [query] from the composer).
class DriveSearchPanel extends ConsumerStatefulWidget {
  const DriveSearchPanel({
    this.query,
    this.onPick,
    this.debounce = const Duration(milliseconds: 300),
    super.key,
  });

  /// From the composer's `/drive <words>`; null shows its own box.
  final String? query;

  /// Null: pops the sheet with the file.
  final ValueChanged<ChatFile>? onPick;
  final Duration debounce;

  @override
  ConsumerState<DriveSearchPanel> createState() => _DriveSearchPanelState();
}

class _DriveSearchPanelState extends ConsumerState<DriveSearchPanel> {
  final TextEditingController _q = TextEditingController();
  Timer? _wait;
  List<FileSearchHit>? _hits;
  bool _failed = false;
  int _asked = 0;

  @override
  void initState() {
    super.initState();
    _ask(widget.query ?? '');
  }

  @override
  void didUpdateWidget(DriveSearchPanel old) {
    super.didUpdateWidget(old);
    if (widget.query != old.query) _later(widget.query ?? '');
  }

  @override
  void dispose() {
    _wait?.cancel();
    _q.dispose();
    super.dispose();
  }

  void _later(String q) {
    _wait?.cancel();
    _wait = Timer(widget.debounce, () => _ask(q));
  }

  void _ask(String q) {
    final n = ++_asked;
    unawaited(
      ref
          .read(filesRepoProvider)
          .search(q)
          .then(
            (hits) {
              if (!mounted || n != _asked) return;
              setState(() {
                _hits = hits;
                _failed = false;
              });
            },
            onError: (Object _) {
              if (!mounted || n != _asked) return;
              setState(() => _failed = true);
            },
          ),
    );
  }

  void _pick(ChatFile f) {
    final on = widget.onPick;
    if (on != null) {
      on(f);
    } else {
      Navigator.of(context).pop(f);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hits = _hits;
    final list = _failed
        ? const Padding(
            padding: EdgeInsets.all(ZinweSpacing.x4),
            child: Text(
              "Couldn't search Google Drive. Try again.",
              style: ZinweType.small,
            ),
          )
        : hits == null
        ? const Padding(
            padding: EdgeInsets.all(ZinweSpacing.x4),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          )
        : hits.isEmpty
        ? const Padding(
            padding: EdgeInsets.all(ZinweSpacing.x4),
            child: Text(
              'No files in Google Drive match that.',
              style: ZinweType.small,
            ),
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final h in hits)
                ListTile(
                  key: ValueKey('drive-${h.file.id}'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(zinweFileIcon(h.file.kind)),
                  title: Text(
                    h.file.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ZinweType.label,
                  ),
                  subtitle: Text(
                    [
                      fileSize(h.file.size),
                      if (h.place != null && h.place!.name.isNotEmpty)
                        h.place!.name,
                    ].join(' · '),
                    style: ZinweType.small,
                  ),
                  onTap: () => _pick(h.file),
                ),
            ],
          );
    if (widget.query != null) return list;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const ValueKey('drive-search'),
          controller: _q,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Search Google Drive',
            prefixIcon: Icon(Icons.search),
            border: OutlineInputBorder(),
          ),
          onChanged: _later,
        ),
        const SizedBox(height: ZinweSpacing.x2),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 360),
          child: SingleChildScrollView(child: list),
        ),
      ],
    );
  }
}

/// Copies [text] and says so.
Future<void> copyAndSay(BuildContext context, String text) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) _say(context, 'Copied');
}
