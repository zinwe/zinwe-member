import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

import '../words.dart';
import 'chat_models.dart';
import 'chat_repo.dart';

enum _Filter { all, unread, groups }

/// MB9a ChatList (app board ChatList-all): All / Unread N / Groups, pinned
/// first, newest first; long-press for Mute, Pin and Mark as read.
class ChatListScreen extends ConsumerStatefulWidget {
  const ChatListScreen({required this.onOpen, this.now, super.key});

  /// Opens a thread by store key (`g12`, `admin`).
  final void Function(String key) onOpen;

  /// The clock (tests).
  final DateTime Function()? now;

  @override
  ConsumerState<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends ConsumerState<ChatListScreen> {
  _Filter _filter = _Filter.all;

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(chatRepoProvider);
    return Scaffold(
      backgroundColor: ZinweColors.surface,
      appBar: AppBar(
        backgroundColor: ZinweColors.surface,
        elevation: 0,
        title: const Text('Chats', style: ZinweType.pageTitle),
      ),
      body: repo == null
          ? const ZinweLoadingState()
          : StreamBuilder<List<ChatSummary>>(
              stream: repo.watchChats(),
              builder: (context, snap) {
                if (snap.hasError) return const ZinweErrorState();
                final all = snap.data;
                if (all == null) return const ZinweLoadingState();
                return _list(context, repo, all);
              },
            ),
    );
  }

  Widget _list(BuildContext context, ChatRepo repo, List<ChatSummary> all) {
    final unread = all.where((c) => c.unread > 0).length;
    final shown = switch (_filter) {
      _Filter.all => all,
      _Filter.unread => all.where((c) => c.unread > 0).toList(),
      _Filter.groups => all.where((c) => c.group).toList(),
    };
    final now = (widget.now ?? DateTime.now)();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            ZinweSpacing.screen,
            0,
            ZinweSpacing.screen,
            ZinweSpacing.x3,
          ),
          child: Row(
            children: [
              _chip('All', _Filter.all),
              const SizedBox(width: ZinweSpacing.x2),
              _chip(unread > 0 ? 'Unread $unread' : 'Unread', _Filter.unread),
              const SizedBox(width: ZinweSpacing.x2),
              _chip('Groups', _Filter.groups),
            ],
          ),
        ),
        Expanded(
          child: shown.isEmpty
              ? ZinweEmptyState(
                  title: _filter == _Filter.unread
                      ? 'All caught up'
                      : 'No chats yet',
                  message: _filter == _Filter.unread
                      ? 'Nothing unread.'
                      : 'Your groups and the admin chat show here.',
                  icon: Icons.chat_bubble_outline,
                )
              : ListView.separated(
                  itemCount: shown.length,
                  separatorBuilder: (_, _) =>
                      const Divider(height: 1, color: ZinweColors.line),
                  itemBuilder: (context, i) =>
                      _row(context, repo, shown[i], now),
                ),
        ),
      ],
    );
  }

  Widget _chip(String label, _Filter f) {
    final on = _filter == f;
    return ChoiceChip(
      label: Text(label),
      selected: on,
      showCheckmark: false,
      selectedColor: ZinweColors.ink,
      backgroundColor: ZinweColors.surface2,
      labelStyle: ZinweType.label.copyWith(
        color: on ? ZinweColors.surface : ZinweColors.ink2,
      ),
      side: BorderSide.none,
      shape: const StadiumBorder(),
      onSelected: (_) => setState(() => _filter = f),
    );
  }

  Widget _row(
    BuildContext context,
    ChatRepo repo,
    ChatSummary c,
    DateTime now,
  ) {
    final bold = c.unread > 0;
    return InkWell(
      key: ValueKey('chat-${c.key}'),
      onTap: () => widget.onOpen(c.key),
      onLongPress: () => unawaited(_menu(context, repo, c)),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: ZinweSpacing.screen,
          vertical: ZinweSpacing.x3,
        ),
        child: Row(
          children: [
            c.group
                ? const CircleAvatar(
                    radius: 22,
                    backgroundColor: ZinweColors.accentTint,
                    child: Icon(
                      Icons.group_outlined,
                      color: ZinweColors.accentText,
                    ),
                  )
                : ZinweAvatar(initials: initialsOf(c.title), size: 44),
            const SizedBox(width: ZinweSpacing.x3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          c.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ZinweType.cardTitle,
                        ),
                      ),
                      if (c.pinned) ...[
                        const SizedBox(width: ZinweSpacing.x1),
                        const Icon(
                          Icons.push_pin_outlined,
                          size: 14,
                          color: ZinweColors.muted,
                          semanticLabel: 'Pinned',
                        ),
                      ],
                      if (c.muted) ...[
                        const SizedBox(width: ZinweSpacing.x1),
                        const Icon(
                          Icons.notifications_off_outlined,
                          size: 14,
                          color: ZinweColors.muted,
                          semanticLabel: 'Muted',
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    c.lastText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ZinweType.small.copyWith(
                      color: bold ? ZinweColors.ink : ZinweColors.muted,
                      fontWeight: bold ? FontWeight.w600 : null,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: ZinweSpacing.x2),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (c.lastAt != null)
                  Text(
                    listTime(c.lastAt!, now),
                    style: ZinweType.small.copyWith(
                      color: bold ? ZinweColors.accentText : ZinweColors.muted,
                    ),
                  ),
                const SizedBox(height: ZinweSpacing.x1),
                if (bold)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    constraints: const BoxConstraints(minWidth: 20),
                    height: 20,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: c.muted ? ZinweColors.faint : ZinweColors.accent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${c.unread}',
                      style: ZinweType.pill.copyWith(
                        color: ZinweColors.surface,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _menu(BuildContext context, ChatRepo repo, ChatSummary c) =>
      showZinweSheet<void>(
        context: context,
        title: c.title,
        builder: (context) => _ChatMenu(chat: c, repo: repo),
      );
}

class _ChatMenu extends StatefulWidget {
  const _ChatMenu({required this.chat, required this.repo});

  final ChatSummary chat;
  final ChatRepo repo;

  @override
  State<_ChatMenu> createState() => _ChatMenuState();
}

class _ChatMenuState extends State<_ChatMenu> {
  late bool _muted = widget.chat.muted;

  Future<void> _run(Future<void> Function() f) async {
    try {
      await f();
    } on Object {
      if (mounted) {
        ScaffoldMessenger.maybeOf(
          context,
        )?.showSnackBar(const SnackBar(content: Text("Couldn't change that.")));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.chat;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!c.admin)
          SwitchListTile(
            key: const ValueKey('chat-mute'),
            title: const Text('Mute this chat', style: ZinweType.body),
            value: _muted,
            activeThumbColor: ZinweColors.accent,
            onChanged: (v) {
              setState(() => _muted = v);
              unawaited(_run(() => widget.repo.setMuted(c.key, muted: v)));
            },
          ),
        if (!c.admin)
          ListTile(
            leading: const Icon(Icons.push_pin_outlined),
            title: Text(
              c.pinned ? 'Unpin from the top' : 'Pin to the top',
              style: ZinweType.body,
            ),
            onTap: () {
              Navigator.of(context).pop();
              unawaited(
                _run(() => widget.repo.setPinned(c.key, pinned: !c.pinned)),
              );
            },
          ),
        ListTile(
          leading: const Icon(Icons.done_all),
          title: const Text('Mark as read', style: ZinweType.body),
          onTap: () {
            Navigator.of(context).pop();
            unawaited(_run(() => widget.repo.markRead(c.key)));
          },
        ),
      ],
    );
  }
}
