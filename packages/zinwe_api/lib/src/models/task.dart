import 'package:json_annotation/json_annotation.dart';

import 'chat_file.dart';
import 'picture.dart';

part 'task.g.dart';

/// Task JSON v2 (contracts/tasks.md §5; member-api T1–T4): today's Task (every
/// old field, same meaning) plus the v1.7 fields. Words such as [status],
/// [kind] or [priority] stay strings, so a word a newer server adds never
/// breaks parsing.
///
/// Per-viewer parts ([me], [chat], [myUndo], [board]) are the caller's own.
@JsonSerializable(createToJson: false)
final class Task {
  const Task({
    required this.id,
    this.rev = 0,
    this.kind = 'assigned',
    this.visibility = 'team',
    this.title = '',
    this.note = '',
    this.due,
    this.dueAt,
    this.priority = 'normal',
    this.status = '',
    this.helpNote = '',
    this.cantdoNote = '',
    this.reopenNote = '',
    this.memberId,
    this.memberName,
    this.memberPicture,
    this.mode,
    this.inOrder = false,
    this.repeat = '',
    this.nextOn,
    this.groupId,
    this.repeatOfId,
    this.messageId,
    this.nudgedAt,
    this.people = const [],
    this.steps = const [],
    this.activity = const [],
    this.attachments = const [],
    this.talkCount = 0,
    this.chat,
    this.me,
    this.myUndo,
    this.board,
    this.createdBy = '',
    this.createdByMemberId,
    this.createdVia = '',
    this.source,
    this.clientId,
    this.deleted = false,
    this.deletedAt,
    this.createdAt,
    this.updatedAt,
    this.statusChangedAt,
    this.statusChangedBy = '',
  });

  factory Task.fromJson(Map<String, Object?> json) => _$TaskFromJson(json);

  final int id;

  /// Only goes up. Drop any event or answer whose `rev` is not above the one
  /// held (R2).
  final int rev;

  /// `assigned` or `personal`.
  final String kind;

  /// `team`, or for personal tasks `private` / `owner_can_read` (D3).
  final String visibility;
  final String title;
  final String note;

  /// New clients read [due], never [dueAt].
  final TaskDue? due;
  final DateTime? dueAt;

  /// `low`, `normal`, `high`.
  final String priority;

  /// Personal: `todo` / `progress` / `done`. Assigned: as today (`sent`,
  /// `seen`, `progress`, `help`, `cantdo`, `review`, `done`, `cancelled`).
  final String status;
  final String helpNote;
  final String cantdoNote;
  final String reopenNote;

  /// The first person on the task (v1.3 field, kept).
  final int? memberId;
  final String? memberName;
  final MemberPicture? memberPicture;

  /// Team tasks: `all` or `any`; null for one person.
  final String? mode;
  final bool inOrder;
  final String repeat;

  /// `YYYY-MM-DD` of the next repeat.
  final String? nextOn;
  final int? groupId;
  final int? repeatOfId;

  /// The task card line in the admin chat.
  final int? messageId;
  final DateTime? nudgedAt;
  final List<TaskPerson> people;

  /// The checklist (L43 word; `steps` on the wire).
  final List<TaskStep> steps;
  final List<TaskActivity> activity;
  final List<TaskAttachment> attachments;

  /// How many thread lines are about this task.
  final int talkCount;
  final TaskChatSummary? chat;

  /// The caller's own view (members only).
  final TaskMe? me;

  /// The caller's undo still open on this task, or null (D1).
  final TaskUndo? myUndo;

  /// Only with `view=day` (D6).
  final TaskBoard? board;

  /// `owner` or `member`.
  final String createdBy;
  final int? createdByMemberId;

  /// `dashboard`, `member_app`, `member_web`, `android`, `extension`, …
  final String createdVia;
  final TaskSource? source;
  final String? clientId;

  /// Personal tasks only: a delete tombstone inside a `changed_since` sync.
  final bool deleted;
  final DateTime? deletedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? statusChangedAt;
  final String statusChangedBy;
}

/// `due`: a day and, when set, a time (`HH:MM`) in the company's zone.
@JsonSerializable(createToJson: false)
final class TaskDue {
  const TaskDue({required this.date, this.time});

  factory TaskDue.fromJson(Map<String, Object?> json) =>
      _$TaskDueFromJson(json);

  /// `YYYY-MM-DD`.
  final String date;

  /// `HH:MM`, or null = any time that day.
  final String? time;

  Map<String, Object?> toJson() => {'date': date, 'time': time};
}

/// One person on a task (`TaskSerializer.get_people`).
@JsonSerializable(createToJson: false)
final class TaskPerson {
  const TaskPerson({
    required this.memberId,
    this.name = '',
    this.role = '',
    this.picture,
    this.state = '',
    this.stepsTotal = 0,
    this.stepsDone = 0,
    this.seenAt,
    this.startedAt,
    this.doneAt,
    this.note = '',
  });

  factory TaskPerson.fromJson(Map<String, Object?> json) =>
      _$TaskPersonFromJson(json);

  final int memberId;
  final String name;
  final String role;
  final MemberPicture? picture;

  /// `sent`, `seen`, `progress`, `help`, `cantdo`, `done`, …
  final String state;
  final int stepsTotal;
  final int stepsDone;
  final DateTime? seenAt;
  final DateTime? startedAt;
  final DateTime? doneAt;

  /// The help / can't-do note when the person raised one.
  final String note;
}

/// One checklist item (`TaskStepSerializer`).
@JsonSerializable(createToJson: false)
final class TaskStep {
  const TaskStep({
    required this.id,
    this.title = '',
    this.done = false,
    this.ownerId,
    this.doneById,
    this.doneAt,
  });

  factory TaskStep.fromJson(Map<String, Object?> json) =>
      _$TaskStepFromJson(json);

  final int id;
  final String title;
  final bool done;

  /// Who ticks it; null = anyone on the task.
  final int? ownerId;
  final int? doneById;
  final DateTime? doneAt;
}

/// One activity row (`TaskActivitySerializer`, v1.6 `id` / undo fields).
@JsonSerializable(createToJson: false)
final class TaskActivity {
  const TaskActivity({
    this.id,
    this.at,
    this.by = '',
    this.action = '',
    this.note = '',
    this.memberId,
    this.memberName,
    this.undoUntil,
    this.undoneAt,
  });

  factory TaskActivity.fromJson(Map<String, Object?> json) =>
      _$TaskActivityFromJson(json);

  /// What `undo_of` names.
  final int? id;
  final DateTime? at;

  /// `owner` or `member`.
  final String by;
  final String action;
  final String note;
  final int? memberId;
  final String? memberName;
  final DateTime? undoUntil;
  final DateTime? undoneAt;
}

/// A file on a task: FileJSON (member routes, member-api §2.4) plus who
/// added it (tasks §5, §6.6).
@JsonSerializable(createToJson: false)
final class TaskAttachment {
  const TaskAttachment({
    required this.file,
    this.addedBy = '',
    this.byMemberId,
    this.addedAt,
  });

  factory TaskAttachment.fromJson(Map<String, Object?> json) =>
      _$TaskAttachmentFromJson(json);

  /// The FileJSON part, read from the same object.
  @JsonKey(readValue: _whole)
  final ChatFile file;

  /// `owner` or `member`.
  final String addedBy;
  final int? byMemberId;
  final DateTime? addedAt;
}

Object? _whole(Map<Object?, Object?> json, String key) => json;

/// The task's thread in one line (`chat_summaries`).
@JsonSerializable(createToJson: false)
final class TaskChatSummary {
  const TaskChatSummary({this.count = 0, this.unread = 0, this.last});

  factory TaskChatSummary.fromJson(Map<String, Object?> json) =>
      _$TaskChatSummaryFromJson(json);

  final int count;

  /// Stale inside a replayed live event: reload after `synced`.
  final int unread;
  final TaskChatLast? last;
}

@JsonSerializable(createToJson: false)
final class TaskChatLast {
  const TaskChatLast({this.text = '', this.by = '', this.at});

  factory TaskChatLast.fromJson(Map<String, Object?> json) =>
      _$TaskChatLastFromJson(json);

  /// At most 140 characters.
  final String text;

  /// First name.
  final String by;
  final DateTime? at;
}

/// The caller's own view of a task (`me_block`).
@JsonSerializable(createToJson: false)
final class TaskMe {
  const TaskMe({
    this.memberId,
    this.turn = false,
    this.canTick = const [],
    this.state = '',
    this.restart = false,
  });

  factory TaskMe.fromJson(Map<String, Object?> json) => _$TaskMeFromJson(json);

  final int? memberId;

  /// It is this member's turn (in-order tasks).
  final bool turn;

  /// Checklist item ids this member may tick now.
  final List<int> canTick;
  final String state;

  /// "Start again" after a reopen.
  final bool restart;
}

/// `my_undo` (D1). In a REST answer count down from [secondsLeft]; inside a
/// live event use `until − server_now` and never [secondsLeft] (F-05b).
@JsonSerializable(createToJson: false)
final class TaskUndo {
  const TaskUndo({
    required this.activityId,
    this.action = '',
    this.until,
    this.secondsLeft = 0,
  });

  factory TaskUndo.fromJson(Map<String, Object?> json) =>
      _$TaskUndoFromJson(json);

  final int activityId;
  final String action;
  final DateTime? until;
  final int secondsLeft;
}

/// The caller's Day board place (`view=day`, tasks §6.3).
@JsonSerializable(createToJson: false)
final class TaskBoard {
  const TaskBoard({this.lane = '', this.rank, this.placed = false});

  factory TaskBoard.fromJson(Map<String, Object?> json) =>
      _$TaskBoardFromJson(json);

  /// `today`, `next` or `done`.
  final String lane;
  final num? rank;

  /// False = the lane is computed (due date), not dragged.
  final bool placed;
}

/// Where a task was made from (a chat line, a shared link, …).
@JsonSerializable(createToJson: false)
final class TaskSource {
  const TaskSource({required this.kind, this.id, this.url});

  factory TaskSource.fromJson(Map<String, Object?> json) =>
      _$TaskSourceFromJson(json);

  /// e.g. `chat_line`.
  final String kind;
  final int? id;
  final String? url;

  Map<String, Object?> toJson() => {'kind': kind, 'id': ?id, 'url': ?url};
}

/// A removal tombstone inside T1 `results` (tasks C33, DECISIONS L46): the
/// task left this caller's set without a delete.
@JsonSerializable(createToJson: false)
final class TaskRemoval {
  const TaskRemoval({
    required this.id,
    this.rev = 0,
    this.kind = '',
    this.reason = '',
    this.updatedAt,
  });

  factory TaskRemoval.fromJson(Map<String, Object?> json) =>
      _$TaskRemovalFromJson(json);

  final int id;

  /// Keep it as a tombstone `rev`, so a late upsert can't bring it back.
  final int rev;
  final String kind;

  /// `deleted`, `unassigned` or `taken`.
  final String reason;
  final DateTime? updatedAt;
}

/// T1 `GET /api/tasks/` answer: tasks, removal tombstones, the keyset cursor
/// and the `server_time` to send as the next `changed_since`.
final class TaskPage {
  const TaskPage({
    this.tasks = const [],
    this.taskJson = const [],
    this.removed = const [],
    this.nextCursor,
    this.serverTime,
    this.truncated = false,
  });

  final List<Task> tasks;

  /// [tasks] as the server sent them, same order (the offline store keeps
  /// the JSON itself).
  final List<Map<String, Object?>> taskJson;
  final List<TaskRemoval> removed;

  /// Null on the last page.
  final String? nextCursor;

  /// The same on every page of one cursor walk (tasks C33 c).
  final DateTime? serverTime;

  /// `view=day` only: a cap (500 open, 100 done today) left tiles out.
  final bool truncated;
}

/// T3 `PUT /api/tasks/<id>/place/` answer. [task] comes with it when the move
/// was a Done or an undo (its `my_undo`).
@JsonSerializable(createToJson: false)
final class TaskPlacement {
  const TaskPlacement({
    required this.taskId,
    this.board,
    this.updatedAt,
    this.task,
  });

  factory TaskPlacement.fromJson(Map<String, Object?> json) =>
      _$TaskPlacementFromJson(json);

  final int taskId;
  final TaskBoard? board;

  /// Compare `task.placed` events with this (they carry no `rev`).
  final DateTime? updatedAt;
  final Task? task;
}

/// A task thread line, the `task_chat_line` shape (core §3.7; not the team
/// chat line): `{id, by: {kind, member_id, name}, body, at}`.
@JsonSerializable(createToJson: false)
final class TaskChatLine {
  const TaskChatLine({required this.id, this.by, this.body = '', this.at});

  factory TaskChatLine.fromJson(Map<String, Object?> json) =>
      _$TaskChatLineFromJson(json);

  final int id;
  final TaskChatBy? by;
  final String body;
  final DateTime? at;
}

@JsonSerializable(createToJson: false)
final class TaskChatBy {
  const TaskChatBy({this.kind = '', this.memberId, this.name = ''});

  factory TaskChatBy.fromJson(Map<String, Object?> json) =>
      _$TaskChatByFromJson(json);

  /// `owner` or `member`.
  final String kind;
  final int? memberId;
  final String name;
}
