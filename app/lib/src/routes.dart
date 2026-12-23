import 'package:zinwe_core/zinwe_core.dart';

/// The member app's own paths (the shared ones are in `ZinweRoutes`).
abstract final class AppRoutes {
  static const String profile = '/profile';
  static const String sessions = '/profile/phones';

  /// MB9a: the chat list and one thread (`/chats/g12`, `/chats/admin`).
  static const String chats = '/chats';
  static String chat(String key) => '/chats/$key';

  /// MB10a: the task list and one task.
  static const String tasks = '/tasks';
  static String task(int id) => '/tasks/$id';

  /// MB10b: the Day board (Today / Next / Done).
  static const String dayBoard = '/tasks/day';
}

/// Where a tapped notification opens (specs/v20.md §3.2). Screens that are
/// not built yet (Work, MB15) open Home.
String pushLocation(PushTarget target) => switch (target) {
  ChatThreadTarget(:final conversationId) => AppRoutes.chat('g$conversationId'),
  AdminChatTarget() => AppRoutes.chat(MemberChatSource.admin),
  TaskTarget(:final taskId) => AppRoutes.task(taskId),
  TasksTodayTarget() => AppRoutes.tasks,
  _ => ZinweRoutes.home,
};
