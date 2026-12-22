import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

import '../words.dart';
import 'chat_models.dart';
import 'chat_repo.dart';

/// MB9a ChatThread (app boards ChatThread-thread / -reply): bubbles with
/// "Seen" ticks (L43), date pills, typing, reply, edit, delete; the
/// composer has "+", "Message {name}" and the mic, no emoji (L45).
class ChatThreadScreen extends ConsumerStatefulWidget {
  const ChatThreadScreen({
    required this.chatKey,
    required this.title,
    this.onBack,
    this.onAttach,
    this.now,
    super.key,
  });

  final String chatKey;

  /// The chat's name: the app bar and "Message {name}".
  final String title;
  final VoidCallback? onBack;

  /// "+": files and photos (MB9b). Null shows it disabled.
  final VoidCallback? onAttach;
  final DateTime Function()? now;

  @override
  ConsumerState<ChatThreadScreen> createState() => _ChatThreadScreenState();
}

class _ChatThreadScreenState extends ConsumerState<ChatThreadScreen> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _focus = FocusNode();
  final ScrollController _scroll = ScrollController();
  bool _loadingOlder = false;
  bool _atStart = false;
  ChatLineView? _replyTo;
  ChatLineView? _editing;
  Timer? _typingAgain;
  Timer? _draftSave;
  bool _typing = false;
  ChatRepo? _repo;
  Stream<List<ChatLineView>>? _lines;
  Stream<List<String>>? _typers;

  @override
  void initState() {
    super.initState();
    _text.addListener(_onText);
    _scroll.addListener(_onScroll);
  }

  void _bind(ChatRepo repo) {
    if (identical(repo, _repo)) return;
    _repo?.closed(widget.chatKey);
    _repo = repo;
    _lines = repo.watchThread(widget.chatKey);
    _typers = repo.watchTyping(widget.chatKey);
    unawaited(repo.opened(widget.chatKey));
    unawaited(repo.markRead(widget.chatKey));
    unawaited(
      repo.draft(widget.chatKey).then((d) {
        if (mounted && _text.text.isEmpty && d.isNotEmpty) _text.text = d;
      }),
    );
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
    if (repo == null || _loadingOlder || _atStart || !_scroll.hasClients) {
      return;
    }
    final p = _scroll.position;
    if (p.pixels < p.maxScrollExtent - 200) return;
    _loadingOlder = true;
    unawaited(
      repo.loadOlder(widget.chatKey).then((n) {
        _loadingOlder = false;
        if (n == 0) _atStart = true;
      }),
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
    if (repo == null || body.isEmpty) return;
    final editing = _editing;
    final reply = _replyTo;
    _stopTyping();
    setState(() {
      _editing = null;
      _replyTo = null;
    });
    _text.clear();
    try {
      if (editing != null && editing.id != null) {
        await repo.edit(widget.chatKey, editing.id!, body);
      } else {
        await repo.send(widget.chatKey, body, replyTo: reply?.id);
      }
      await repo.saveDraft(widget.chatKey, '');
    } on Object {
      if (mounted) _toast("Couldn't save that change.");
    }
  }

  void _toast(String text) =>
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(text)));

  Future<void> _lineMenu(ChatLineView line) async {
    final repo = _repo;
    if (repo == null || line.deleted || line.pending) return;
    final can = repo.abilities(widget.chatKey);
    final now = (widget.now ?? DateTime.now)();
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

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(chatRepoProvider);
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
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title, style: ZinweType.heading),
            if (_typers != null)
              StreamBuilder<List<String>>(
                stream: _typers,
                builder: (context, snap) {
                  final names = snap.data ?? const [];
                  if (names.isEmpty) return const SizedBox.shrink();
                  return Text(
                    names.length == 1
                        ? '${names.single} is typing…'
                        : '${names.length} people are typing…',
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
                Expanded(
                  child: StreamBuilder<List<ChatLineView>>(
                    stream: _lines,
                    builder: (context, snap) {
                      if (snap.hasError) return const ZinweErrorState();
                      final lines = snap.data;
                      if (lines == null) return const ZinweLoadingState();
                      if (lines.isEmpty) {
                        return const ZinweEmptyState(
                          title: 'No messages yet',
                          message: 'Say hello.',
                          icon: Icons.chat_bubble_outline,
                        );
                      }
                      return _thread(lines);
                    },
                  ),
                ),
                _composer(),
              ],
            ),
    );
  }

  Widget _thread(List<ChatLineView> lines) {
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

  Widget _composer() {
    final replying = _replyTo;
    final editing = _editing;
    final has = _text.text.trim().isNotEmpty;
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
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
                  onPressed: widget.onAttach,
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
                      hintText: 'Message ${widget.title}',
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
