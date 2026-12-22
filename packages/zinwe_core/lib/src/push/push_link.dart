import 'package:flutter/foundation.dart';

import '../env/app_kind.dart';

/// Where a tapped push opens (specs/v20.md §3.2). The router never opens a
/// URL from push data: anything it does not know opens the start screen.
@immutable
sealed class PushTarget {
  const PushTarget();
}

/// Member: Home. Business: Team today.
final class HomeTarget extends PushTarget {
  const HomeTarget();
  @override
  bool operator ==(Object other) => other is HomeTarget;
  @override
  int get hashCode => 0;
  @override
  String toString() => 'HomeTarget()';
}

/// A group or direct chat (`/chat/g/<id>`).
final class ChatThreadTarget extends PushTarget {
  const ChatThreadTarget(this.conversationId);
  final int conversationId;
  @override
  bool operator ==(Object other) =>
      other is ChatThreadTarget && other.conversationId == conversationId;
  @override
  int get hashCode => conversationId;
  @override
  String toString() => 'ChatThreadTarget($conversationId)';
}

/// Member: the admin chat (`/chat/admin`). Business: the admin chat with
/// one member (`/app/chat?member=<id>`).
final class AdminChatTarget extends PushTarget {
  const AdminChatTarget([this.memberId]);
  final int? memberId;
  @override
  bool operator ==(Object other) =>
      other is AdminChatTarget && other.memberId == memberId;
  @override
  int get hashCode => Object.hash('admin', memberId);
  @override
  String toString() => 'AdminChatTarget($memberId)';
}

/// One task (`/tasks/<id>`, `/app/tasks?task=<id>`).
final class TaskTarget extends PushTarget {
  const TaskTarget(this.taskId);
  final int taskId;
  @override
  bool operator ==(Object other) =>
      other is TaskTarget && other.taskId == taskId;
  @override
  int get hashCode => Object.hash('task', taskId);
  @override
  String toString() => 'TaskTarget($taskId)';
}

/// Member: the Tasks tab on today. Business: the Day board
/// (`/tasks?view=day`).
final class TasksTodayTarget extends PushTarget {
  const TasksTodayTarget();
  @override
  bool operator ==(Object other) => other is TasksTodayTarget;
  @override
  int get hashCode => 1;
  @override
  String toString() => 'TasksTodayTarget()';
}

/// Member: the Work tab (`/work`, `/work/alerts`).
final class WorkTarget extends PushTarget {
  const WorkTarget({this.alerts = false});
  final bool alerts;
  @override
  bool operator ==(Object other) =>
      other is WorkTarget && other.alerts == alerts;
  @override
  int get hashCode => Object.hash('work', alerts);
  @override
  String toString() => 'WorkTarget(alerts: $alerts)';
}

/// Business: the Approvals list (an `approval` push about a member).
final class ApprovalsTarget extends PushTarget {
  const ApprovalsTarget([this.memberId]);
  final int? memberId;
  @override
  bool operator ==(Object other) =>
      other is ApprovalsTarget && other.memberId == memberId;
  @override
  int get hashCode => Object.hash('approvals', memberId);
  @override
  String toString() => 'ApprovalsTarget($memberId)';
}

/// Business: one member's day (`/app/activity?member=<id>`).
final class MemberDayTarget extends PushTarget {
  const MemberDayTarget(this.memberId);
  final int memberId;
  @override
  bool operator ==(Object other) =>
      other is MemberDayTarget && other.memberId == memberId;
  @override
  int get hashCode => Object.hash('day', memberId);
  @override
  String toString() => 'MemberDayTarget($memberId)';
}

/// Business: the alerts web view (`/app/alerts`).
final class AlertsTarget extends PushTarget {
  const AlertsTarget();
  @override
  bool operator ==(Object other) => other is AlertsTarget;
  @override
  int get hashCode => 2;
  @override
  String toString() => 'AlertsTarget()';
}

/// Maps a push `link` to a screen (§3.2). [pushKind] is the push's `kind`:
/// an `approval` push about a member opens Approvals, not the member's day.
/// Only in-app paths are read; a full URL (any scheme), a broken value or
/// an unknown path opens [HomeTarget].
PushTarget resolvePushLink(AppKind app, String? link, {String? pushKind}) {
  final raw = link?.trim() ?? '';
  if (!raw.startsWith('/') || raw.startsWith('//')) return const HomeTarget();
  final Uri uri;
  try {
    uri = Uri.parse(raw);
  } on FormatException {
    return const HomeTarget();
  }
  if (uri.hasScheme || uri.hasAuthority) return const HomeTarget();
  final parts = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  final q = uri.queryParameters;
  int? id(String? s) {
    final n = int.tryParse(s ?? '');
    return n != null && n > 0 ? n : null;
  }

  // The Business app's links live under /app (owner_feed); the member's
  // under /. Both shapes are read in both apps where they mean the same.
  final path = parts.isNotEmpty && parts.first == 'app'
      ? parts.sublist(1)
      : parts;
  switch (path) {
    case ['chat', 'g', final g] when id(g) != null:
      return ChatThreadTarget(id(g)!);
    case ['chat', 'admin'] when app == AppKind.member:
      return const AdminChatTarget();
    case ['chat'] when app == AppKind.business && id(q['member']) != null:
      return AdminChatTarget(id(q['member']));
    case ['tasks', final t] when id(t) != null:
      return TaskTarget(id(t)!);
    case ['tasks'] when id(q['task']) != null:
      return TaskTarget(id(q['task'])!);
    case ['tasks'] when q['view'] == 'day':
      return const TasksTodayTarget();
    case ['work'] when app == AppKind.member:
      return const WorkTarget();
    case ['work', 'alerts'] when app == AppKind.member:
      return const WorkTarget(alerts: true);
    case ['activity'] when app == AppKind.business:
      final member = id(q['member']);
      if (pushKind == 'approval') return ApprovalsTarget(member);
      if (member != null) return MemberDayTarget(member);
      return const HomeTarget();
    case ['alerts'] when app == AppKind.business:
      return const AlertsTarget();
    default:
      return const HomeTarget();
  }
}
