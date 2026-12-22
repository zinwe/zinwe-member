import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_features/zinwe_features.dart';

import '../data.dart';
import '../routes.dart';

/// The owner's first name for "only {owner} can reopen it" (L39).
String _owner(WidgetRef ref) =>
    ref.watch(memberMeProvider).value?.company.ownerFirstName ?? 'your owner';

/// MB9a chat list on the member app's routes.
class ChatsPage extends ConsumerWidget {
  const ChatsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ChatListScreen(onOpen: (key) => context.push(AppRoutes.chat(key)));
}

/// MB9a thread; its title comes from the chat list in the store.
class ChatThreadPage extends ConsumerWidget {
  const ChatThreadPage({required this.chatKey, super.key});

  final String chatKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(chatRepoProvider);
    return StreamBuilder<List<ChatSummary>>(
      stream: repo?.watchChats(),
      builder: (context, snap) {
        final chat = snap.data?.where((c) => c.key == chatKey).firstOrNull;
        return ChatThreadScreen(
          chatKey: chatKey,
          title: chat?.title ?? (chatKey == 'admin' ? 'Admin chat' : 'Chat'),
          onBack: () => context.canPop() ? context.pop() : context.go('/'),
        );
      },
    );
  }
}

/// MB10a task list.
class TasksPage extends ConsumerWidget {
  const TasksPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => TasksScreen(
    ownerName: _owner(ref),
    onOpen: (id) => context.push(AppRoutes.task(id)),
  );
}

/// MB10a one task.
class TaskOpenPage extends ConsumerWidget {
  const TaskOpenPage({required this.taskId, super.key});

  final int taskId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => TaskOpenScreen(
    taskId: taskId,
    ownerName: _owner(ref),
    onBack: () => context.canPop() ? context.pop() : context.go('/'),
  );
}
