import 'package:json_annotation/json_annotation.dart';

import 'chat_file.dart';
import 'picture.dart';

part 'chat.g.dart';

/// Who wrote a line (`_by`, `z_chat/services.py`).
@JsonSerializable(createToJson: false)
final class ChatBy {
  const ChatBy({this.kind = ChatByKind.unknown, this.memberId, this.name = ''});

  factory ChatBy.fromJson(Map<String, Object?> json) => _$ChatByFromJson(json);

  @JsonKey(unknownEnumValue: ChatByKind.unknown)
  final ChatByKind kind;

  /// Null for the owner and system lines.
  final int? memberId;
  final String name;
}

enum ChatByKind { owner, member, system, unknown }

/// The quoted line of a reply (body at most 300 characters).
@JsonSerializable(createToJson: false)
final class ChatReplyTo {
  const ChatReplyTo({required this.id, this.by, this.body = ''});

  factory ChatReplyTo.fromJson(Map<String, Object?> json) =>
      _$ChatReplyToFromJson(json);

  final int id;
  final ChatBy? by;
  final String body;
}

/// One reader in "Seen by" (L43).
@JsonSerializable(createToJson: false)
final class ChatSeen {
  const ChatSeen({this.memberId, this.name = ''});

  factory ChatSeen.fromJson(Map<String, Object?> json) =>
      _$ChatSeenFromJson(json);

  /// Null = the owner.
  final int? memberId;
  final String name;
}

/// A team chat line (core §3.7 `Line`, member-api C4–C7).
@JsonSerializable(createToJson: false)
final class ChatLine {
  const ChatLine({
    required this.id,
    this.by,
    this.body = '',
    this.replyTo,
    this.taskId,
    this.system = false,
    this.edited = false,
    this.editedAt,
    this.deleted = false,
    this.at,
    this.seenBy = const [],
    this.file,
    this.clientRef,
  });

  factory ChatLine.fromJson(Map<String, Object?> json) =>
      _$ChatLineFromJson(json);

  final int id;
  final ChatBy? by;
  final String body;
  final ChatReplyTo? replyTo;
  final int? taskId;
  final bool system;
  final bool edited;

  /// L10: when the body last changed; "which copy wins" uses it (§3.8).
  final DateTime? editedAt;
  final bool deleted;
  final DateTime? at;
  final List<ChatSeen> seenBy;
  final ChatFile? file;

  /// Echo of the sender's `client_ref` on a POST answer (core §3.7).
  final String? clientRef;
}

/// The newest line of a chat, for the list (140 characters).
@JsonSerializable(createToJson: false)
final class ChatLast {
  const ChatLast({this.text = '', this.by = '', this.at, this.taskId});

  factory ChatLast.fromJson(Map<String, Object?> json) =>
      _$ChatLastFromJson(json);

  final String text;

  /// First name of the writer; empty for a system line.
  final String by;
  final DateTime? at;
  final int? taskId;
}

/// Someone in a group.
@JsonSerializable(createToJson: false)
final class ChatPerson {
  const ChatPerson({
    required this.memberId,
    this.name = '',
    this.role = '',
    this.picture,
  });

  factory ChatPerson.fromJson(Map<String, Object?> json) =>
      _$ChatPersonFromJson(json);

  final int memberId;
  final String name;
  final String role;
  final MemberPicture? picture;
}

/// A group or direct chat as a member sees it (`conversation_json`,
/// member-api C1–C3, C9).
@JsonSerializable(createToJson: false)
final class Conversation {
  const Conversation({
    required this.id,
    this.kind = ConversationKind.group,
    this.name = '',
    this.icon = '',
    this.announce = false,
    this.unread = 0,
    this.last,
    this.lastMessageAt,
    this.pinned = false,
    this.muted = false,
    this.readOnly = false,
    this.canPost = true,
    this.memberId,
    this.picture,
    this.members = const [],
  });

  factory Conversation.fromJson(Map<String, Object?> json) =>
      _$ConversationFromJson(json);

  final int id;

  @JsonKey(unknownEnumValue: ConversationKind.group)
  final ConversationKind kind;

  /// Group name, or the other person's name in a direct chat.
  final String name;
  final String icon;
  final bool announce;
  final int unread;
  final ChatLast? last;
  final DateTime? lastMessageAt;
  final bool pinned;
  final bool muted;

  /// History only (left the group, or a direct chat that can't go on).
  final bool readOnly;
  final bool canPost;

  /// The other person in a direct chat.
  final int? memberId;
  final MemberPicture? picture;
  final List<ChatPerson> members;
}

enum ConversationKind { group, direct }

/// A teammate this member may start a direct chat with (C10).
@JsonSerializable(createToJson: false)
final class TeamPerson {
  const TeamPerson({
    required this.memberId,
    this.name = '',
    this.role = '',
    this.directId,
    this.picture,
  });

  factory TeamPerson.fromJson(Map<String, Object?> json) =>
      _$TeamPersonFromJson(json);

  final int memberId;
  final String name;
  final String role;

  /// The existing direct chat with them, if any.
  final int? directId;
  final MemberPicture? picture;
}

/// An admin chat line (owner ↔ this member; `MessageSerializer`,
/// member-api A1–A2). [task] is the live task card on `kind: task` lines,
/// kept raw until the task models land (MB10a).
@JsonSerializable(createToJson: false)
final class AdminMessage {
  const AdminMessage({
    required this.id,
    this.sender = '',
    this.channel = '',
    this.kind = '',
    this.title = '',
    this.body,
    this.severity = '',
    this.createdAt,
    this.readByOwner = false,
    this.readByMember = false,
    this.deliveredAt,
    this.readByMemberAt,
    this.task,
    this.aboutTask,
    this.aboutTodo,
    this.file,
    this.editedAt,
    this.clientRef,
  });

  factory AdminMessage.fromJson(Map<String, Object?> json) =>
      _$AdminMessageFromJson(json);

  final int id;

  /// `owner` or `member`.
  final String sender;
  final String channel;
  final String kind;
  final String title;

  /// Null (never "") when the line has no second line.
  final String? body;
  final String severity;
  final DateTime? createdAt;
  final bool readByOwner;
  final bool readByMember;
  final DateTime? deliveredAt;
  final DateTime? readByMemberAt;
  final Map<String, Object?>? task;
  final int? aboutTask;
  final int? aboutTodo;
  final ChatFile? file;
  final DateTime? editedAt;
  final String? clientRef;
}
