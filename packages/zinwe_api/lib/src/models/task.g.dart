// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'task.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Task _$TaskFromJson(Map<String, dynamic> json) => $checkedCreate(
  'Task',
  json,
  ($checkedConvert) {
    final val = Task(
      id: $checkedConvert('id', (v) => (v as num).toInt()),
      rev: $checkedConvert('rev', (v) => (v as num?)?.toInt() ?? 0),
      kind: $checkedConvert('kind', (v) => v as String? ?? 'assigned'),
      visibility: $checkedConvert('visibility', (v) => v as String? ?? 'team'),
      title: $checkedConvert('title', (v) => v as String? ?? ''),
      note: $checkedConvert('note', (v) => v as String? ?? ''),
      due: $checkedConvert(
        'due',
        (v) => v == null ? null : TaskDue.fromJson(v as Map<String, dynamic>),
      ),
      dueAt: $checkedConvert(
        'due_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      priority: $checkedConvert('priority', (v) => v as String? ?? 'normal'),
      status: $checkedConvert('status', (v) => v as String? ?? ''),
      helpNote: $checkedConvert('help_note', (v) => v as String? ?? ''),
      cantdoNote: $checkedConvert('cantdo_note', (v) => v as String? ?? ''),
      reopenNote: $checkedConvert('reopen_note', (v) => v as String? ?? ''),
      memberId: $checkedConvert('member_id', (v) => (v as num?)?.toInt()),
      memberName: $checkedConvert('member_name', (v) => v as String?),
      memberPicture: $checkedConvert(
        'member_picture',
        (v) => v == null
            ? null
            : MemberPicture.fromJson(v as Map<String, dynamic>),
      ),
      mode: $checkedConvert('mode', (v) => v as String?),
      inOrder: $checkedConvert('in_order', (v) => v as bool? ?? false),
      repeat: $checkedConvert('repeat', (v) => v as String? ?? ''),
      nextOn: $checkedConvert('next_on', (v) => v as String?),
      groupId: $checkedConvert('group_id', (v) => (v as num?)?.toInt()),
      repeatOfId: $checkedConvert('repeat_of_id', (v) => (v as num?)?.toInt()),
      messageId: $checkedConvert('message_id', (v) => (v as num?)?.toInt()),
      nudgedAt: $checkedConvert(
        'nudged_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      people: $checkedConvert(
        'people',
        (v) =>
            (v as List<dynamic>?)
                ?.map((e) => TaskPerson.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
      ),
      steps: $checkedConvert(
        'steps',
        (v) =>
            (v as List<dynamic>?)
                ?.map((e) => TaskStep.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
      ),
      activity: $checkedConvert(
        'activity',
        (v) =>
            (v as List<dynamic>?)
                ?.map((e) => TaskActivity.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
      ),
      attachments: $checkedConvert(
        'attachments',
        (v) =>
            (v as List<dynamic>?)
                ?.map((e) => TaskAttachment.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
      ),
      talkCount: $checkedConvert(
        'talk_count',
        (v) => (v as num?)?.toInt() ?? 0,
      ),
      chat: $checkedConvert(
        'chat',
        (v) => v == null
            ? null
            : TaskChatSummary.fromJson(v as Map<String, dynamic>),
      ),
      me: $checkedConvert(
        'me',
        (v) => v == null ? null : TaskMe.fromJson(v as Map<String, dynamic>),
      ),
      myUndo: $checkedConvert(
        'my_undo',
        (v) => v == null ? null : TaskUndo.fromJson(v as Map<String, dynamic>),
      ),
      board: $checkedConvert(
        'board',
        (v) => v == null ? null : TaskBoard.fromJson(v as Map<String, dynamic>),
      ),
      createdBy: $checkedConvert('created_by', (v) => v as String? ?? ''),
      createdByMemberId: $checkedConvert(
        'created_by_member_id',
        (v) => (v as num?)?.toInt(),
      ),
      createdVia: $checkedConvert('created_via', (v) => v as String? ?? ''),
      source: $checkedConvert(
        'source',
        (v) =>
            v == null ? null : TaskSource.fromJson(v as Map<String, dynamic>),
      ),
      clientId: $checkedConvert('client_id', (v) => v as String?),
      deleted: $checkedConvert('deleted', (v) => v as bool? ?? false),
      deletedAt: $checkedConvert(
        'deleted_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      createdAt: $checkedConvert(
        'created_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      updatedAt: $checkedConvert(
        'updated_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      statusChangedAt: $checkedConvert(
        'status_changed_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      statusChangedBy: $checkedConvert(
        'status_changed_by',
        (v) => v as String? ?? '',
      ),
    );
    return val;
  },
  fieldKeyMap: const {
    'dueAt': 'due_at',
    'helpNote': 'help_note',
    'cantdoNote': 'cantdo_note',
    'reopenNote': 'reopen_note',
    'memberId': 'member_id',
    'memberName': 'member_name',
    'memberPicture': 'member_picture',
    'inOrder': 'in_order',
    'nextOn': 'next_on',
    'groupId': 'group_id',
    'repeatOfId': 'repeat_of_id',
    'messageId': 'message_id',
    'nudgedAt': 'nudged_at',
    'talkCount': 'talk_count',
    'myUndo': 'my_undo',
    'createdBy': 'created_by',
    'createdByMemberId': 'created_by_member_id',
    'createdVia': 'created_via',
    'clientId': 'client_id',
    'deletedAt': 'deleted_at',
    'createdAt': 'created_at',
    'updatedAt': 'updated_at',
    'statusChangedAt': 'status_changed_at',
    'statusChangedBy': 'status_changed_by',
  },
);

TaskDue _$TaskDueFromJson(Map<String, dynamic> json) =>
    $checkedCreate('TaskDue', json, ($checkedConvert) {
      final val = TaskDue(
        date: $checkedConvert('date', (v) => v as String),
        time: $checkedConvert('time', (v) => v as String?),
      );
      return val;
    });

TaskPerson _$TaskPersonFromJson(Map<String, dynamic> json) => $checkedCreate(
  'TaskPerson',
  json,
  ($checkedConvert) {
    final val = TaskPerson(
      memberId: $checkedConvert('member_id', (v) => (v as num).toInt()),
      name: $checkedConvert('name', (v) => v as String? ?? ''),
      role: $checkedConvert('role', (v) => v as String? ?? ''),
      picture: $checkedConvert(
        'picture',
        (v) => v == null
            ? null
            : MemberPicture.fromJson(v as Map<String, dynamic>),
      ),
      state: $checkedConvert('state', (v) => v as String? ?? ''),
      stepsTotal: $checkedConvert(
        'steps_total',
        (v) => (v as num?)?.toInt() ?? 0,
      ),
      stepsDone: $checkedConvert(
        'steps_done',
        (v) => (v as num?)?.toInt() ?? 0,
      ),
      seenAt: $checkedConvert(
        'seen_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      startedAt: $checkedConvert(
        'started_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      doneAt: $checkedConvert(
        'done_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      note: $checkedConvert('note', (v) => v as String? ?? ''),
    );
    return val;
  },
  fieldKeyMap: const {
    'memberId': 'member_id',
    'stepsTotal': 'steps_total',
    'stepsDone': 'steps_done',
    'seenAt': 'seen_at',
    'startedAt': 'started_at',
    'doneAt': 'done_at',
  },
);

TaskStep _$TaskStepFromJson(Map<String, dynamic> json) => $checkedCreate(
  'TaskStep',
  json,
  ($checkedConvert) {
    final val = TaskStep(
      id: $checkedConvert('id', (v) => (v as num).toInt()),
      title: $checkedConvert('title', (v) => v as String? ?? ''),
      done: $checkedConvert('done', (v) => v as bool? ?? false),
      ownerId: $checkedConvert('owner_id', (v) => (v as num?)?.toInt()),
      doneById: $checkedConvert('done_by_id', (v) => (v as num?)?.toInt()),
      doneAt: $checkedConvert(
        'done_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
    );
    return val;
  },
  fieldKeyMap: const {
    'ownerId': 'owner_id',
    'doneById': 'done_by_id',
    'doneAt': 'done_at',
  },
);

TaskActivity _$TaskActivityFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      'TaskActivity',
      json,
      ($checkedConvert) {
        final val = TaskActivity(
          id: $checkedConvert('id', (v) => (v as num?)?.toInt()),
          at: $checkedConvert(
            'at',
            (v) => v == null ? null : DateTime.parse(v as String),
          ),
          by: $checkedConvert('by', (v) => v as String? ?? ''),
          action: $checkedConvert('action', (v) => v as String? ?? ''),
          note: $checkedConvert('note', (v) => v as String? ?? ''),
          memberId: $checkedConvert('member_id', (v) => (v as num?)?.toInt()),
          memberName: $checkedConvert('member_name', (v) => v as String?),
          undoUntil: $checkedConvert(
            'undo_until',
            (v) => v == null ? null : DateTime.parse(v as String),
          ),
          undoneAt: $checkedConvert(
            'undone_at',
            (v) => v == null ? null : DateTime.parse(v as String),
          ),
        );
        return val;
      },
      fieldKeyMap: const {
        'memberId': 'member_id',
        'memberName': 'member_name',
        'undoUntil': 'undo_until',
        'undoneAt': 'undone_at',
      },
    );

TaskAttachment _$TaskAttachmentFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      'TaskAttachment',
      json,
      ($checkedConvert) {
        final val = TaskAttachment(
          file: $checkedConvert(
            'file',
            (v) => ChatFile.fromJson(v as Map<String, dynamic>),
            readValue: _whole,
          ),
          addedBy: $checkedConvert('added_by', (v) => v as String? ?? ''),
          byMemberId: $checkedConvert(
            'by_member_id',
            (v) => (v as num?)?.toInt(),
          ),
          addedAt: $checkedConvert(
            'added_at',
            (v) => v == null ? null : DateTime.parse(v as String),
          ),
        );
        return val;
      },
      fieldKeyMap: const {
        'addedBy': 'added_by',
        'byMemberId': 'by_member_id',
        'addedAt': 'added_at',
      },
    );

TaskChatSummary _$TaskChatSummaryFromJson(Map<String, dynamic> json) =>
    $checkedCreate('TaskChatSummary', json, ($checkedConvert) {
      final val = TaskChatSummary(
        count: $checkedConvert('count', (v) => (v as num?)?.toInt() ?? 0),
        unread: $checkedConvert('unread', (v) => (v as num?)?.toInt() ?? 0),
        last: $checkedConvert(
          'last',
          (v) => v == null
              ? null
              : TaskChatLast.fromJson(v as Map<String, dynamic>),
        ),
      );
      return val;
    });

TaskChatLast _$TaskChatLastFromJson(Map<String, dynamic> json) =>
    $checkedCreate('TaskChatLast', json, ($checkedConvert) {
      final val = TaskChatLast(
        text: $checkedConvert('text', (v) => v as String? ?? ''),
        by: $checkedConvert('by', (v) => v as String? ?? ''),
        at: $checkedConvert(
          'at',
          (v) => v == null ? null : DateTime.parse(v as String),
        ),
      );
      return val;
    });

TaskMe _$TaskMeFromJson(Map<String, dynamic> json) =>
    $checkedCreate('TaskMe', json, ($checkedConvert) {
      final val = TaskMe(
        memberId: $checkedConvert('member_id', (v) => (v as num?)?.toInt()),
        turn: $checkedConvert('turn', (v) => v as bool? ?? false),
        canTick: $checkedConvert(
          'can_tick',
          (v) =>
              (v as List<dynamic>?)?.map((e) => (e as num).toInt()).toList() ??
              const [],
        ),
        state: $checkedConvert('state', (v) => v as String? ?? ''),
        restart: $checkedConvert('restart', (v) => v as bool? ?? false),
      );
      return val;
    }, fieldKeyMap: const {'memberId': 'member_id', 'canTick': 'can_tick'});

TaskUndo _$TaskUndoFromJson(Map<String, dynamic> json) => $checkedCreate(
  'TaskUndo',
  json,
  ($checkedConvert) {
    final val = TaskUndo(
      activityId: $checkedConvert('activity_id', (v) => (v as num).toInt()),
      action: $checkedConvert('action', (v) => v as String? ?? ''),
      until: $checkedConvert(
        'until',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      secondsLeft: $checkedConvert(
        'seconds_left',
        (v) => (v as num?)?.toInt() ?? 0,
      ),
    );
    return val;
  },
  fieldKeyMap: const {
    'activityId': 'activity_id',
    'secondsLeft': 'seconds_left',
  },
);

TaskBoard _$TaskBoardFromJson(Map<String, dynamic> json) =>
    $checkedCreate('TaskBoard', json, ($checkedConvert) {
      final val = TaskBoard(
        lane: $checkedConvert('lane', (v) => v as String? ?? ''),
        rank: $checkedConvert('rank', (v) => v as num?),
        placed: $checkedConvert('placed', (v) => v as bool? ?? false),
      );
      return val;
    });

TaskSource _$TaskSourceFromJson(Map<String, dynamic> json) =>
    $checkedCreate('TaskSource', json, ($checkedConvert) {
      final val = TaskSource(
        kind: $checkedConvert('kind', (v) => v as String),
        id: $checkedConvert('id', (v) => (v as num?)?.toInt()),
        url: $checkedConvert('url', (v) => v as String?),
      );
      return val;
    });

TaskRemoval _$TaskRemovalFromJson(Map<String, dynamic> json) =>
    $checkedCreate('TaskRemoval', json, ($checkedConvert) {
      final val = TaskRemoval(
        id: $checkedConvert('id', (v) => (v as num).toInt()),
        rev: $checkedConvert('rev', (v) => (v as num?)?.toInt() ?? 0),
        kind: $checkedConvert('kind', (v) => v as String? ?? ''),
        reason: $checkedConvert('reason', (v) => v as String? ?? ''),
        updatedAt: $checkedConvert(
          'updated_at',
          (v) => v == null ? null : DateTime.parse(v as String),
        ),
      );
      return val;
    }, fieldKeyMap: const {'updatedAt': 'updated_at'});

TaskPlacement _$TaskPlacementFromJson(Map<String, dynamic> json) =>
    $checkedCreate('TaskPlacement', json, ($checkedConvert) {
      final val = TaskPlacement(
        taskId: $checkedConvert('task_id', (v) => (v as num).toInt()),
        board: $checkedConvert(
          'board',
          (v) =>
              v == null ? null : TaskBoard.fromJson(v as Map<String, dynamic>),
        ),
        updatedAt: $checkedConvert(
          'updated_at',
          (v) => v == null ? null : DateTime.parse(v as String),
        ),
        task: $checkedConvert(
          'task',
          (v) => v == null ? null : Task.fromJson(v as Map<String, dynamic>),
        ),
      );
      return val;
    }, fieldKeyMap: const {'taskId': 'task_id', 'updatedAt': 'updated_at'});

TaskChatLine _$TaskChatLineFromJson(Map<String, dynamic> json) =>
    $checkedCreate('TaskChatLine', json, ($checkedConvert) {
      final val = TaskChatLine(
        id: $checkedConvert('id', (v) => (v as num).toInt()),
        by: $checkedConvert(
          'by',
          (v) =>
              v == null ? null : TaskChatBy.fromJson(v as Map<String, dynamic>),
        ),
        body: $checkedConvert('body', (v) => v as String? ?? ''),
        at: $checkedConvert(
          'at',
          (v) => v == null ? null : DateTime.parse(v as String),
        ),
      );
      return val;
    });

TaskChatBy _$TaskChatByFromJson(Map<String, dynamic> json) =>
    $checkedCreate('TaskChatBy', json, ($checkedConvert) {
      final val = TaskChatBy(
        kind: $checkedConvert('kind', (v) => v as String? ?? ''),
        memberId: $checkedConvert('member_id', (v) => (v as num?)?.toInt()),
        name: $checkedConvert('name', (v) => v as String? ?? ''),
      );
      return val;
    }, fieldKeyMap: const {'memberId': 'member_id'});
