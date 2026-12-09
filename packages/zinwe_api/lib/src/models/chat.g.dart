// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'chat.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ChatBy _$ChatByFromJson(Map<String, dynamic> json) =>
    $checkedCreate('ChatBy', json, ($checkedConvert) {
      final val = ChatBy(
        kind: $checkedConvert(
          'kind',
          (v) =>
              $enumDecodeNullable(
                _$ChatByKindEnumMap,
                v,
                unknownValue: ChatByKind.unknown,
              ) ??
              ChatByKind.unknown,
        ),
        memberId: $checkedConvert('member_id', (v) => (v as num?)?.toInt()),
        name: $checkedConvert('name', (v) => v as String? ?? ''),
      );
      return val;
    }, fieldKeyMap: const {'memberId': 'member_id'});

const _$ChatByKindEnumMap = {
  ChatByKind.owner: 'owner',
  ChatByKind.member: 'member',
  ChatByKind.system: 'system',
  ChatByKind.unknown: 'unknown',
};

ChatReplyTo _$ChatReplyToFromJson(Map<String, dynamic> json) =>
    $checkedCreate('ChatReplyTo', json, ($checkedConvert) {
      final val = ChatReplyTo(
        id: $checkedConvert('id', (v) => (v as num).toInt()),
        by: $checkedConvert(
          'by',
          (v) => v == null ? null : ChatBy.fromJson(v as Map<String, dynamic>),
        ),
        body: $checkedConvert('body', (v) => v as String? ?? ''),
      );
      return val;
    });

ChatSeen _$ChatSeenFromJson(Map<String, dynamic> json) =>
    $checkedCreate('ChatSeen', json, ($checkedConvert) {
      final val = ChatSeen(
        memberId: $checkedConvert('member_id', (v) => (v as num?)?.toInt()),
        name: $checkedConvert('name', (v) => v as String? ?? ''),
      );
      return val;
    }, fieldKeyMap: const {'memberId': 'member_id'});

ChatLine _$ChatLineFromJson(Map<String, dynamic> json) => $checkedCreate(
  'ChatLine',
  json,
  ($checkedConvert) {
    final val = ChatLine(
      id: $checkedConvert('id', (v) => (v as num).toInt()),
      by: $checkedConvert(
        'by',
        (v) => v == null ? null : ChatBy.fromJson(v as Map<String, dynamic>),
      ),
      body: $checkedConvert('body', (v) => v as String? ?? ''),
      replyTo: $checkedConvert(
        'reply_to',
        (v) =>
            v == null ? null : ChatReplyTo.fromJson(v as Map<String, dynamic>),
      ),
      taskId: $checkedConvert('task_id', (v) => (v as num?)?.toInt()),
      system: $checkedConvert('system', (v) => v as bool? ?? false),
      edited: $checkedConvert('edited', (v) => v as bool? ?? false),
      editedAt: $checkedConvert(
        'edited_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      deleted: $checkedConvert('deleted', (v) => v as bool? ?? false),
      at: $checkedConvert(
        'at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      seenBy: $checkedConvert(
        'seen_by',
        (v) =>
            (v as List<dynamic>?)
                ?.map((e) => ChatSeen.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
      ),
      file: $checkedConvert(
        'file',
        (v) => v == null ? null : ChatFile.fromJson(v as Map<String, dynamic>),
      ),
      clientRef: $checkedConvert('client_ref', (v) => v as String?),
    );
    return val;
  },
  fieldKeyMap: const {
    'replyTo': 'reply_to',
    'taskId': 'task_id',
    'editedAt': 'edited_at',
    'seenBy': 'seen_by',
    'clientRef': 'client_ref',
  },
);

ChatLast _$ChatLastFromJson(Map<String, dynamic> json) =>
    $checkedCreate('ChatLast', json, ($checkedConvert) {
      final val = ChatLast(
        text: $checkedConvert('text', (v) => v as String? ?? ''),
        by: $checkedConvert('by', (v) => v as String? ?? ''),
        at: $checkedConvert(
          'at',
          (v) => v == null ? null : DateTime.parse(v as String),
        ),
        taskId: $checkedConvert('task_id', (v) => (v as num?)?.toInt()),
      );
      return val;
    }, fieldKeyMap: const {'taskId': 'task_id'});

ChatPerson _$ChatPersonFromJson(Map<String, dynamic> json) =>
    $checkedCreate('ChatPerson', json, ($checkedConvert) {
      final val = ChatPerson(
        memberId: $checkedConvert('member_id', (v) => (v as num).toInt()),
        name: $checkedConvert('name', (v) => v as String? ?? ''),
        role: $checkedConvert('role', (v) => v as String? ?? ''),
        picture: $checkedConvert(
          'picture',
          (v) => v == null
              ? null
              : MemberPicture.fromJson(v as Map<String, dynamic>),
        ),
      );
      return val;
    }, fieldKeyMap: const {'memberId': 'member_id'});

Conversation _$ConversationFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      'Conversation',
      json,
      ($checkedConvert) {
        final val = Conversation(
          id: $checkedConvert('id', (v) => (v as num).toInt()),
          kind: $checkedConvert(
            'kind',
            (v) =>
                $enumDecodeNullable(
                  _$ConversationKindEnumMap,
                  v,
                  unknownValue: ConversationKind.group,
                ) ??
                ConversationKind.group,
          ),
          name: $checkedConvert('name', (v) => v as String? ?? ''),
          icon: $checkedConvert('icon', (v) => v as String? ?? ''),
          announce: $checkedConvert('announce', (v) => v as bool? ?? false),
          unread: $checkedConvert('unread', (v) => (v as num?)?.toInt() ?? 0),
          last: $checkedConvert(
            'last',
            (v) =>
                v == null ? null : ChatLast.fromJson(v as Map<String, dynamic>),
          ),
          lastMessageAt: $checkedConvert(
            'last_message_at',
            (v) => v == null ? null : DateTime.parse(v as String),
          ),
          pinned: $checkedConvert('pinned', (v) => v as bool? ?? false),
          muted: $checkedConvert('muted', (v) => v as bool? ?? false),
          readOnly: $checkedConvert('read_only', (v) => v as bool? ?? false),
          canPost: $checkedConvert('can_post', (v) => v as bool? ?? true),
          memberId: $checkedConvert('member_id', (v) => (v as num?)?.toInt()),
          picture: $checkedConvert(
            'picture',
            (v) => v == null
                ? null
                : MemberPicture.fromJson(v as Map<String, dynamic>),
          ),
          members: $checkedConvert(
            'members',
            (v) =>
                (v as List<dynamic>?)
                    ?.map((e) => ChatPerson.fromJson(e as Map<String, dynamic>))
                    .toList() ??
                const [],
          ),
        );
        return val;
      },
      fieldKeyMap: const {
        'lastMessageAt': 'last_message_at',
        'readOnly': 'read_only',
        'canPost': 'can_post',
        'memberId': 'member_id',
      },
    );

const _$ConversationKindEnumMap = {
  ConversationKind.group: 'group',
  ConversationKind.direct: 'direct',
};

TeamPerson _$TeamPersonFromJson(Map<String, dynamic> json) =>
    $checkedCreate('TeamPerson', json, ($checkedConvert) {
      final val = TeamPerson(
        memberId: $checkedConvert('member_id', (v) => (v as num).toInt()),
        name: $checkedConvert('name', (v) => v as String? ?? ''),
        role: $checkedConvert('role', (v) => v as String? ?? ''),
        directId: $checkedConvert('direct_id', (v) => (v as num?)?.toInt()),
        picture: $checkedConvert(
          'picture',
          (v) => v == null
              ? null
              : MemberPicture.fromJson(v as Map<String, dynamic>),
        ),
      );
      return val;
    }, fieldKeyMap: const {'memberId': 'member_id', 'directId': 'direct_id'});

AdminMessage _$AdminMessageFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      'AdminMessage',
      json,
      ($checkedConvert) {
        final val = AdminMessage(
          id: $checkedConvert('id', (v) => (v as num).toInt()),
          sender: $checkedConvert('sender', (v) => v as String? ?? ''),
          channel: $checkedConvert('channel', (v) => v as String? ?? ''),
          kind: $checkedConvert('kind', (v) => v as String? ?? ''),
          title: $checkedConvert('title', (v) => v as String? ?? ''),
          body: $checkedConvert('body', (v) => v as String?),
          severity: $checkedConvert('severity', (v) => v as String? ?? ''),
          createdAt: $checkedConvert(
            'created_at',
            (v) => v == null ? null : DateTime.parse(v as String),
          ),
          readByOwner: $checkedConvert(
            'read_by_owner',
            (v) => v as bool? ?? false,
          ),
          readByMember: $checkedConvert(
            'read_by_member',
            (v) => v as bool? ?? false,
          ),
          deliveredAt: $checkedConvert(
            'delivered_at',
            (v) => v == null ? null : DateTime.parse(v as String),
          ),
          readByMemberAt: $checkedConvert(
            'read_by_member_at',
            (v) => v == null ? null : DateTime.parse(v as String),
          ),
          task: $checkedConvert('task', (v) => v as Map<String, dynamic>?),
          aboutTask: $checkedConvert('about_task', (v) => (v as num?)?.toInt()),
          aboutTodo: $checkedConvert('about_todo', (v) => (v as num?)?.toInt()),
          file: $checkedConvert(
            'file',
            (v) =>
                v == null ? null : ChatFile.fromJson(v as Map<String, dynamic>),
          ),
          editedAt: $checkedConvert(
            'edited_at',
            (v) => v == null ? null : DateTime.parse(v as String),
          ),
          clientRef: $checkedConvert('client_ref', (v) => v as String?),
        );
        return val;
      },
      fieldKeyMap: const {
        'createdAt': 'created_at',
        'readByOwner': 'read_by_owner',
        'readByMember': 'read_by_member',
        'deliveredAt': 'delivered_at',
        'readByMemberAt': 'read_by_member_at',
        'aboutTask': 'about_task',
        'aboutTodo': 'about_todo',
        'editedAt': 'edited_at',
        'clientRef': 'client_ref',
      },
    );
