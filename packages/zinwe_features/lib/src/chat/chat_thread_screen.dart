import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_core/zinwe_core.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

import '../files/file_views.dart';
import '../files/files_repo.dart';
import '../words.dart';
import 'chat_list_screen.dart' show chatChangeRefused, typingLine;
import 'chat_models.dart';
import 'chat_repo.dart';
import 'classify.dart';
import 'smart_line.dart';

/// MB9a ChatThread (app boards ChatThread-thread / -reply): bubbles with
/// "Seen" ticks (L43), date pills, typing, reply, edit, delete; the header
/// has the bell (mute) and "…" (pin, mark as read); the composer has "+",
/// "Message {name}" and the mic, no emoji (L45). Lines from others that
/// arrive while the thread is open are marked read, and once more on close.
///
/// MB9b / MB11: smart chips and cards on the words, file cards, voice
/// notes, Secret cards; "+" opens the attach sheet (Camera, Gallery, Files
/// go to the company's Drive; Google Drive search sends a `file_ref`), and
/// `/drive <words>` in the composer searches Drive in place.
class ChatThreadScreen extends ConsumerStatefulWidget {
  const ChatThreadScreen({
    required this.chatKey,
    this.title,
    this.onBack,
    this.onAttach,
    this.now,
    this.onOpenLink,
    this.onOpenTask,
    this.onOpenSecret,
    this.onNewTask,
    super.key,
  });

  final String chatKey;

  /// The chat's name until the list in the store names it: the app bar and
  /// "Message {name}".
  final String? title;
  final VoidCallback? onBack;

  /// "+" instead of the attach sheet (a host with its own sheet).
  final VoidCallback? onAttach;
  final DateTime Function()? now;

  /// A link, a phone number, an e-mail address or a map in a line.
  final ValueChanged<Uri>? onOpenLink;

  /// "task #12" in a line.
  final ValueChanged<int>? onOpenTask;

  /// A Secret card on a line: opens it in Notes. Null: not openable here.
  final ValueChanged<int>? onOpenSecret;

  /// The attach sheet's "New task". Null: greyed out.
  final VoidCallback? onNewTask;

  @override
  ConsumerState<ChatThreadScreen> createState() => _ChatThreadScreenState();
}

class _ChatThreadScreenState extends ConsumerState<ChatThreadScreen> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _focus = FocusNode();
  final ScrollController _scroll = ScrollController();
  bool _loadingOlder = false;
  bool _atStart = false;
  bool _olderFailed = false;
  ChatLineView? _replyTo;
  ChatLineView? _editing;
  Timer? _typingAgain;
  Timer? _draftSave;
  Timer? _readSoon;
  bool _typing = false;
  ChatRepo? _repo;
  StreamSubscription<List<ChatLineView>>? _linesSub;
  List<ChatLineView>? _lines;
  Object? _linesError;
  Stream<List<String>>? _typers;
  Stream<List<ChatSummary>>? _chats;
  Stream<List<UploadJob>>? _uploads;
  ChatSummary? _chat;

  /// A Drive file picked with `/drive`, sent with the next line.
  ChatFile? _driveFile;

  /// The newest line from someone else already marked read here.
  int _readUpTo = 0;
  bool _unreadSince = false;

  @override
  void initState() {
    super.initState();
    _text.addListener(_onText);
    _scroll.addListener(_onScroll);
  }

  void _bind(ChatRepo repo) {
    if (identical(repo, _repo)) return;
    _repo?.closed(widget.chatKey);
    unawaited(_linesSub?.cancel());
    _repo = repo;
    _lines = null;
    _linesSub = repo
        .watchThread(widget.chatKey)
        .listen(
          _onLines,
          onError: (Object e) {
            if (mounted) setState(() => _linesError = e);
          },
        );
    _typers = repo.watchTyping(widget.chatKey);
    _chats = repo.watchChats();
    _uploads = ref.read(filesRepoProvider).watchUploads();
    unawaited(repo.opened(widget.chatKey));
    unawaited(repo.markRead(widget.chatKey));
    unawaited(
      repo.draft(widget.chatKey).then((d) {
        if (mounted && _text.text.isEmpty && d.isNotEmpty) _text.text = d;
      }),
    );
  }

  void _onLines(List<ChatLineView> lines) {
    if (!mounted) return;
    final first = _lines == null;
    setState(() {
      _lines = lines;
      _linesError = null;
    });
    var newest = 0;
    for (final l in lines) {
      final id = l.id;
      if (id != null && !l.mine && id > newest) newest = id;
    }
    if (first) {
      // The open itself sent the read mark.
      _readUpTo = newest;
      return;
    }
    if (newest > _readUpTo) {
      // A line from someone else arrived while the thread is on screen:
      // mark it read so its sender sees "Seen" (L43, a1c #5).
      _readUpTo = newest;
      _unreadSince = true;
      _readSoon?.cancel();
      _readSoon = Timer(const Duration(milliseconds: 400), _markRead);
    }
  }

  void _markRead() {
    final repo = _repo;
    if (repo == null || !_unreadSince) return;
    _unreadSince = false;
    unawaited(repo.markRead(widget.chatKey));
  }

  void _onText() {
    setState(() {});
    final repo = _repo;
    if (repo == null || _editing != null) return;
    final has = _text.text.trim().isNotEmpty;
    if (has && !_typing) {
      _typing = true;
      repo.typing(widget.chatKey, on: true);
      _typingAgain = Timer.periodic(const Duration(seconds: 4), (_) {
        if (_typing) repo.typing(widget.chatKey, on: true);
      });
    } else if (!has && _typing) {
      _stopTyping();
    }
    _draftSave?.cancel();
    _draftSave = Timer(const Duration(milliseconds: 600), () {
      unawaited(repo.saveDraft(widget.chatKey, _text.text));
    });
  }

  /// The list is reversed: its far end is the oldest line held.
  void _onScroll() {
    final repo = _repo;
    if (repo == null || !_scroll.hasClients) return;
    final p = _scroll.position;
    if (p.pixels < p.maxScrollExtent - 200) {
      // Scrolled away from the oldest line: a failed page may ask again.
      _olderFailed = false;
      return;
    }
    if (_loadingOlder || _atStart || _olderFailed) return;
    _loadingOlder = true;
    unawaited(
      repo
          .loadOlder(widget.chatKey)
          .then(
            (n) {
              _loadingOlder = false;
              if (n == 0) _atStart = true;
            },
            // Offline: not the start. The next scroll back up tries again
            // (a1c #8), not every pixel of this one.
            onError: (Object _) {
              _loadingOlder = false;
              _olderFailed = true;
            },
          ),
    );
  }

  void _stopTyping() {
    _typingAgain?.cancel();
    if (_typing) _repo?.typing(widget.chatKey, on: false);
    _typing = false;
  }

  @override
  void dispose() {
    _stopTyping();
    _draftSave?.cancel();
    _readSoon?.cancel();
    _markRead();
    unawaited(_linesSub?.cancel());
    final repo = _repo;
    if (repo != null && _editing == null) {
      unawaited(repo.saveDraft(widget.chatKey, _text.text));
    }
    repo?.closed(widget.chatKey);
    _text.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final repo = _repo;
    final body = _text.text.trim();
    final drive = _driveFile;
    if (repo != null && drive != null && _editing == null) {
      await _sendDrive(repo, drive, body);
      return;
    }
    if (repo == null || body.isEmpty || _driveQuery != null) return;
    final editing = _editing;
    final reply = _replyTo;
    if (editing != null && editing.id != null) {
      await _saveEdit(repo, editing, body);
      return;
    }
    _stopTyping();
    setState(() => _replyTo = null);
    _text.clear();
    try {
      // Queued in the outbox: it shows at once and survives offline.
      await repo.send(widget.chatKey, body, replyTo: reply?.id);
      await repo.saveDraft(widget.chatKey, '');
    } on Object {
      if (mounted) {
        _text.text = body;
        setState(() => _replyTo = reply);
        _toast("Couldn't send that. Try again.");
      }
    }
  }

  Future<void> _sendDrive(ChatRepo repo, ChatFile file, String body) async {
    final reply = _replyTo;
    _stopTyping();
    setState(() {
      _driveFile = null;
      _replyTo = null;
    });
    _text.clear();
    try {
      await repo.sendDriveFile(
        widget.chatKey,
        file,
        body: body,
        replyTo: reply?.id,
      );
      await repo.saveDraft(widget.chatKey, '');
    } on Object {
      if (mounted) {
        _text.text = body;
        setState(() {
          _driveFile = file;
          _replyTo = reply;
        });
        _toast("Couldn't send that. Try again.");
      }
    }
  }

  /// `/drive <words>`: the words to search Drive for; null when the
  /// composer holds something else.
  ///
  /// Only when this member may send files through Drive (v20 §1.1:
  /// "Attach, mic and /drive follow files_send"); else it is plain text.
  String? get _driveQuery {
    final t = _text.text;
    if (_editing != null || !t.startsWith('/drive')) return null;
    if (ref.read(filesSendProvider) != FilesSend.drive) return null;
    if (t.length > 6 && t[6] != ' ') return null;
    return t.length > 7 ? t.substring(7) : '';
  }

  void _pickDrive(ChatFile f) {
    setState(() => _driveFile = f);
    _text.clear();
    _focus.requestFocus();
  }

  /// Where a picked file goes. While the chat's kind is not known yet (the
  /// list is still loading, or the chat is not in it) it counts as direct:
  /// refused under DR7 rather than sent to a 404.
  FileTarget _target() {
    final key = widget.chatKey;
    if (key == ChatRepoKeys.admin) return const FileTarget.admin();
    final id = int.tryParse(key.substring(1)) ?? 0;
    final chat = _chat;
    return chat != null && chat.group
        ? FileTarget.group(id)
        : FileTarget.direct(id);
  }

  Future<void> _attach() async {
    final target = _target();
    final choice = await showAttachSheet(
      context,
      ref,
      newTask: widget.onNewTask != null,
      refused: target.kind == 'direct' ? refusalText('direct_chat') : null,
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case AttachPicked(:final files):
        final repo = ref.read(filesRepoProvider);
        for (final f in files) {
          try {
            await repo.upload(f, target: target, convKey: widget.chatKey);
          } on FileRefusal catch (e) {
            if (mounted) _toast(e.message);
            return;
          }
        }
      case AttachDrive(:final file):
        _pickDrive(file);
      case AttachOther(what: 'task'):
        widget.onNewTask?.call();
      case AttachOther():
        break;
    }
  }

  /// An edit is sent online only. The text and edit mode stay until the
  /// server took it; on failure nothing typed is lost (a1c #8, #22).
  Future<void> _saveEdit(ChatRepo repo, ChatLineView line, String body) async {
    try {
      await repo.edit(widget.chatKey, line.id!, body);
    } on Object {
      if (mounted) _toast("Couldn't save that change. Try again.");
      return;
    }
    if (!mounted) return;
    setState(() => _editing = null);
    _text.clear();
  }

  void _toast(String text) =>
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(text)));

  Future<void> _lineMenu(ChatLineView line) async {
    final repo = _repo;
    if (repo == null || line.deleted || line.pending) return;
    final can = repo.abilities(widget.chatKey);
    // The 15-minute window counts on the server's clock (a1c #22).
    final now = widget.now?.call() ?? await repo.serverNow();
    if (!mounted) return;
    final canEdit =
        can.edit &&
        line.mine &&
        now.difference(line.at) < ChatAbilities.editWindow;
    final canDelete = can.delete && line.mine;
    if (!can.reply && !canEdit && !canDelete) return;
    final choice = await showZinweSheet<String>(
      context: context,
      title: 'Message',
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (can.reply)
            ListTile(
              leading: const Icon(Icons.reply),
              title: const Text('Reply', style: ZinweType.body),
              onTap: () => Navigator.of(context).pop('reply'),
            ),
          if (canEdit)
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Edit', style: ZinweType.body),
              onTap: () => Navigator.of(context).pop('edit'),
            ),
          if (canDelete)
            ListTile(
              leading: const Icon(
                Icons.delete_outline,
                color: ZinweColors.danger,
              ),
              title: Text(
                'Delete',
                style: ZinweType.body.copyWith(color: ZinweColors.danger),
              ),
              onTap: () => Navigator.of(context).pop('delete'),
            ),
        ],
      ),
    );
    if (!mounted) return;
    switch (choice) {
      case 'reply':
        setState(() {
          _editing = null;
          _replyTo = line;
        });
        _focus.requestFocus();
      case 'edit':
        setState(() {
          _replyTo = null;
          _editing = line;
        });
        _text.text = line.body;
        _focus.requestFocus();
      case 'delete':
        try {
          await _repo?.delete(widget.chatKey, line.id!);
        } on Object {
          if (mounted) _toast("Couldn't delete that message.");
        }
    }
  }

  Future<void> _flag(Future<void> Function() f) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      await f();
    } on Object catch (e) {
      messenger?.showSnackBar(SnackBar(content: Text(chatChangeRefused(e))));
    }
  }

  List<Widget> _actions(ChatRepo repo, ChatSummary? chat) {
    final group = chat != null && !chat.admin;
    return [
      if (group)
        IconButton(
          key: const ValueKey('thread-bell'),
          icon: Icon(
            chat.muted
                ? Icons.notifications_off_outlined
                : Icons.notifications_none,
          ),
          tooltip: chat.muted ? 'Unmute this chat' : 'Mute this chat',
          onPressed: () => unawaited(
            _flag(() => repo.setMuted(widget.chatKey, muted: !chat.muted)),
          ),
        ),
      PopupMenuButton<String>(
        key: const ValueKey('thread-more'),
        icon: const Icon(Icons.more_horiz),
        tooltip: 'More',
        onSelected: (v) => unawaited(
          _flag(
            () => switch (v) {
              'pin' => repo.setPinned(widget.chatKey, pinned: true),
              'unpin' => repo.setPinned(widget.chatKey, pinned: false),
              _ => repo.markRead(widget.chatKey),
            },
          ),
        ),
        itemBuilder: (context) => [
          if (group)
            PopupMenuItem(
              value: chat.pinned ? 'unpin' : 'pin',
              child: Text(
                chat.pinned ? 'Unpin from the top' : 'Pin to the top',
              ),
            ),
          const PopupMenuItem(value: 'read', child: Text('Mark as read')),
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(chatRepoProvider);
    // Kept live while the screen is open, so the attach sheet reads the
    // answer of /me (files_send, company) and not its loading state.
    ref
      ..watch(filesSendProvider)
      ..watch(companyNameProvider);
    if (repo != null) _bind(repo);
    return StreamBuilder<List<ChatSummary>>(
      stream: _chats,
      builder: (context, chatsSnap) {
        final chat = chatsSnap.data
            ?.where((c) => c.key == widget.chatKey)
            .firstOrNull;
        _chat = chat ?? _chat;
        final title =
            chat?.title ??
            widget.title ??
            (widget.chatKey == ChatRepoKeys.admin ? 'Admin chat' : 'Chat');
        return _scaffold(repo, chat, title);
      },
    );
  }

  Widget _scaffold(ChatRepo? repo, ChatSummary? chat, String title) {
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
        actions: repo == null ? null : _actions(repo, chat),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: ZinweType.heading),
            if (_typers != null)
              StreamBuilder<List<String>>(
                stream: _typers,
                builder: (context, snap) {
                  final names = snap.data ?? const [];
                  if (names.isEmpty) return const SizedBox.shrink();
                  return Text(
                    typingLine(names),
                    style: ZinweType.small.copyWith(
                      color: ZinweColors.accentText,
                    ),
                  );
                },
              ),
          ],
        ),
      ),
      body: repo == null
          ? const ZinweLoadingState()
          : Column(
              children: [
                Expanded(child: _body()),
                _composer(title),
              ],
            ),
    );
  }

  Widget _body() => StreamBuilder<List<UploadJob>>(
    stream: _uploads,
    builder: (context, snap) {
      final jobs = [
        for (final j in snap.data ?? const <UploadJob>[])
          if (j.convKey == widget.chatKey && j.phase != UploadPhase.sending) j,
      ];
      return _lineList(jobs);
    },
  );

  Widget _lineList(List<UploadJob> jobs) {
    if (_linesError != null) return const ZinweErrorState();
    final lines = _lines;
    if (lines == null) return const ZinweLoadingState();
    if (lines.isEmpty && jobs.isEmpty) {
      return const ZinweEmptyState(
        title: 'No messages yet',
        message: 'Say hello.',
        icon: Icons.chat_bubble_outline,
      );
    }
    return _thread(lines, jobs);
  }

  Widget? _attachment(ChatLineView line) {
    final file = line.file;
    if (file != null) return ChatFileTile(file: file);
    final secret = line.secret;
    if (secret != null) {
      final open = widget.onOpenSecret;
      return ZinweSecretCardBubble(
        title: secret.title,
        onOpen: open == null ? null : () => open(secret.noteId),
      );
    }
    return null;
  }

  Widget? _content(ChatLineView line) {
    if (line.deleted || line.body.isEmpty) return null;
    final smart = classify(line.body);
    if (isPlain(smart)) return null;
    return SmartLine(
      smart: smart,
      onOpenLink: widget.onOpenLink,
      onOpenTask: widget.onOpenTask,
    );
  }

  Widget _thread(List<ChatLineView> lines, List<UploadJob> jobs) {
    final now = (widget.now ?? DateTime.now)();
    final items = <Widget>[];
    String? day;
    for (final line in lines) {
      final label = dayLabel(line.at, now);
      if (label != day) {
        day = label;
        items.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: ZinweSpacing.x3),
            child: Center(child: ZinweDatePill(label)),
          ),
        );
      }
      items.add(
        Padding(
          key: ValueKey(line.id ?? line.clientRef),
          padding: const EdgeInsets.only(bottom: ZinweSpacing.x2),
          child: ZinweChatBubble(
            body: line.deleted ? 'This message was deleted' : line.body,
            time: clockTime(line.at),
            mine: line.mine,
            senderName: line.mine ? null : line.sender,
            initials: line.mine ? null : initialsOf(line.sender),
            state: line.state,
            seenBy: line.seenBy,
            edited: line.edited,
            deleted: line.deleted,
            replyAuthor: line.replyAuthor,
            replyText: line.replyText,
            onRetry: line.state == ZinweLineState.failed
                ? () => unawaited(_repo?.retry(line.clientRef!))
                : null,
            onLongPress: () => unawaited(_lineMenu(line)),
            attachment: _attachment(line),
            content: _content(line),
          ),
        ),
      );
    }
    for (final job in jobs) {
      items.add(
        Padding(
          key: ValueKey('upload-${job.id}'),
          padding: const EdgeInsets.only(bottom: ZinweSpacing.x2),
          child: ZinweChatBubble(
            body: job.body,
            time: clockTime(job.createdAt),
            mine: true,
            // A stopped upload says why and has Try again on its card; the
            // bubble does not offer a second retry.
            state: job.phase == UploadPhase.failed
                ? ZinweLineState.sent
                : ZinweLineState.sending,
            attachment: UploadJobTile(job: job),
          ),
        ),
      );
    }
    // Newest at the bottom, kept in view.
    return ListView(
      controller: _scroll,
      reverse: true,
      padding: const EdgeInsets.symmetric(horizontal: ZinweSpacing.x4),
      children: items.reversed.toList(),
    );
  }

  Widget _composer(String title) {
    final replying = _replyTo;
    final editing = _editing;
    final drive = _driveFile;
    final query = _driveQuery;
    final has =
        (_text.text.trim().isNotEmpty && query == null) || drive != null;
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (query != null)
            // A Material, not a coloured box: the result rows' ink shows.
            Material(
              key: const ValueKey('composer-drive'),
              color: ZinweColors.surface,
              shape: const Border(top: BorderSide(color: ZinweColors.line)),
              child: Container(
                constraints: const BoxConstraints(maxHeight: 240),
                padding: const EdgeInsets.symmetric(
                  horizontal: ZinweSpacing.x4,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: ZinweSpacing.x2),
                        child: ZinweSectionHeader('Google Drive'),
                      ),
                      DriveSearchPanel(query: query, onPick: _pickDrive),
                    ],
                  ),
                ),
              ),
            ),
          if (drive != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                ZinweSpacing.x4,
                ZinweSpacing.x2,
                ZinweSpacing.x4,
                0,
              ),
              child: ZinweFileCard(
                key: const ValueKey('composer-drive-file'),
                name: drive.name,
                kind: drive.kind,
                subtitle: '${fileSize(drive.size)} · on Google Drive',
                onRemove: () => setState(() => _driveFile = null),
              ),
            ),
          if (replying != null || editing != null)
            Container(
              color: ZinweColors.surface2,
              padding: const EdgeInsets.fromLTRB(
                ZinweSpacing.x4,
                ZinweSpacing.x2,
                ZinweSpacing.x1,
                ZinweSpacing.x2,
              ),
              child: Row(
                children: [
                  Container(width: 3, height: 32, color: ZinweColors.accent),
                  const SizedBox(width: ZinweSpacing.x2),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          editing != null
                              ? 'Editing your message'
                              : 'Replying to ${replying!.mine ? 'yourself' : replying.sender}',
                          style: ZinweType.label.copyWith(
                            color: ZinweColors.accentText,
                          ),
                        ),
                        Text(
                          (editing ?? replying)!.body,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ZinweType.small,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('composer-cancel'),
                    icon: const Icon(Icons.close, size: 20),
                    tooltip: editing != null ? 'Stop editing' : 'Cancel reply',
                    onPressed: () {
                      if (editing != null) _text.clear();
                      setState(() {
                        _replyTo = null;
                        _editing = null;
                      });
                    },
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(ZinweSpacing.x2),
            child: Row(
              children: [
                IconButton(
                  key: const ValueKey('composer-plus'),
                  icon: const Icon(Icons.add),
                  tooltip: 'Add a file or photo',
                  onPressed: _editing != null
                      ? null
                      : widget.onAttach ?? () => unawaited(_attach()),
                ),
                Expanded(
                  child: TextField(
                    key: const ValueKey('composer-field'),
                    controller: _text,
                    focusNode: _focus,
                    minLines: 1,
                    maxLines: 5,
                    textCapitalization: TextCapitalization.sentences,
                    style: ZinweType.chat,
                    decoration: InputDecoration(
                      hintText: 'Message $title',
                      filled: true,
                      fillColor: ZinweColors.surface2,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: ZinweSpacing.x4,
                        vertical: ZinweSpacing.x2,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(22),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: ZinweSpacing.x1),
                has
                    ? IconButton.filled(
                        key: const ValueKey('composer-send'),
                        style: IconButton.styleFrom(
                          backgroundColor: ZinweColors.accent,
                        ),
                        icon: const Icon(
                          Icons.send,
                          color: ZinweColors.surface,
                        ),
                        tooltip: editing != null ? 'Save' : 'Send',
                        onPressed: () => unawaited(_send()),
                      )
                    : const IconButton(
                        key: ValueKey('composer-mic'),
                        icon: Icon(Icons.mic_none),
                        tooltip: 'Voice notes come soon',
                        onPressed: null,
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
