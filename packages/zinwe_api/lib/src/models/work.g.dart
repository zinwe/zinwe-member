// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'work.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

WorkToday _$WorkTodayFromJson(Map<String, dynamic> json) => $checkedCreate(
  'WorkToday',
  json,
  ($checkedConvert) {
    final val = WorkToday(
      date: $checkedConvert('date', (v) => v as String?),
      serverTime: $checkedConvert(
        'server_time',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      offlineAfterS: $checkedConvert(
        'offline_after_s',
        (v) => (v as num?)?.toInt() ?? 180,
      ),
      pc: $checkedConvert(
        'pc',
        (v) => v == null ? null : WorkPc.fromJson(v as Map<String, dynamic>),
      ),
      day: $checkedConvert(
        'day',
        (v) => v == null ? null : WorkDay.fromJson(v as Map<String, dynamic>),
      ),
      log: $checkedConvert(
        'log',
        (v) =>
            (v as List<dynamic>?)
                ?.map((e) => WorkLogRow.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
      ),
      asks: $checkedConvert(
        'asks',
        (v) =>
            (v as List<dynamic>?)
                ?.map((e) => WorkAsk.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
      ),
      health: $checkedConvert(
        'health',
        (v) =>
            (v as List<dynamic>?)
                ?.map((e) => WorkHealth.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
      ),
      alerts: $checkedConvert(
        'alerts',
        (v) => (v as List<dynamic>?)
            ?.map((e) => e as Map<String, dynamic>)
            .toList(),
      ),
    );
    return val;
  },
  fieldKeyMap: const {
    'serverTime': 'server_time',
    'offlineAfterS': 'offline_after_s',
  },
);

WorkPc _$WorkPcFromJson(Map<String, dynamic> json) => $checkedCreate(
  'WorkPc',
  json,
  ($checkedConvert) {
    final val = WorkPc(
      id: $checkedConvert('id', (v) => (v as num).toInt()),
      name: $checkedConvert('name', (v) => v as String? ?? ''),
      online: $checkedConvert('online', (v) => v as bool? ?? false),
      lastSeenAt: $checkedConvert(
        'last_seen_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      updateNeeded: $checkedConvert(
        'update_needed',
        (v) => v as bool? ?? false,
      ),
      consent: $checkedConvert('consent', (v) => v as String? ?? ''),
    );
    return val;
  },
  fieldKeyMap: const {
    'lastSeenAt': 'last_seen_at',
    'updateNeeded': 'update_needed',
  },
);

WorkDay _$WorkDayFromJson(Map<String, dynamic> json) => $checkedCreate(
  'WorkDay',
  json,
  ($checkedConvert) {
    final val = WorkDay(
      state: $checkedConvert('state', (v) => v as String? ?? ''),
      since: $checkedConvert(
        'since',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      workedSeconds: $checkedConvert(
        'worked_seconds',
        (v) => (v as num?)?.toInt() ?? 0,
      ),
      breakSeconds: $checkedConvert(
        'break_seconds',
        (v) => (v as num?)?.toInt() ?? 0,
      ),
      breaks: $checkedConvert('breaks', (v) => (v as num?)?.toInt() ?? 0),
      workingToday: $checkedConvert(
        'working_today',
        (v) => v as bool? ?? false,
      ),
      holidayToday: $checkedConvert('holiday_today', (v) => v as String?),
      leaveToday: $checkedConvert('leave_today', (v) => v),
    );
    return val;
  },
  fieldKeyMap: const {
    'workedSeconds': 'worked_seconds',
    'breakSeconds': 'break_seconds',
    'workingToday': 'working_today',
    'holidayToday': 'holiday_today',
    'leaveToday': 'leave_today',
  },
);

WorkLogRow _$WorkLogRowFromJson(Map<String, dynamic> json) => $checkedCreate(
  'WorkLogRow',
  json,
  ($checkedConvert) {
    final val = WorkLogRow(
      id: $checkedConvert('id', (v) => (v as num).toInt()),
      state: $checkedConvert('state', (v) => v as String? ?? ''),
      at: $checkedConvert(
        'at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      reason: $checkedConvert('reason', (v) => v as String? ?? ''),
      note: $checkedConvert('note', (v) => v as String? ?? ''),
      approval: $checkedConvert('approval', (v) => v as String? ?? ''),
      decisionNote: $checkedConvert('decision_note', (v) => v as String? ?? ''),
    );
    return val;
  },
  fieldKeyMap: const {'decisionNote': 'decision_note'},
);

WorkAsk _$WorkAskFromJson(Map<String, dynamic> json) =>
    $checkedCreate('WorkAsk', json, ($checkedConvert) {
      final val = WorkAsk(
        id: $checkedConvert('id', (v) => (v as num).toInt()),
        kind: $checkedConvert('kind', (v) => v as String? ?? ''),
        state: $checkedConvert('state', (v) => v as String? ?? ''),
        at: $checkedConvert(
          'at',
          (v) => v == null ? null : DateTime.parse(v as String),
        ),
        reason: $checkedConvert('reason', (v) => v as String? ?? ''),
        note: $checkedConvert('note', (v) => v as String? ?? ''),
      );
      return val;
    });

WorkHealth _$WorkHealthFromJson(Map<String, dynamic> json) =>
    $checkedCreate('WorkHealth', json, ($checkedConvert) {
      final val = WorkHealth(
        kind: $checkedConvert('kind', (v) => v as String? ?? ''),
        title: $checkedConvert('title', (v) => v as String? ?? ''),
      );
      return val;
    });

Leave _$LeaveFromJson(Map<String, dynamic> json) => $checkedCreate(
  'Leave',
  json,
  ($checkedConvert) {
    final val = Leave(
      id: $checkedConvert('id', (v) => (v as num).toInt()),
      memberId: $checkedConvert('member_id', (v) => (v as num?)?.toInt()),
      memberName: $checkedConvert('member_name', (v) => v as String? ?? ''),
      date: $checkedConvert('date', (v) => v as String?),
      half: $checkedConvert('half', (v) => v as String? ?? ''),
      status: $checkedConvert('status', (v) => v as String? ?? ''),
      note: $checkedConvert('note', (v) => v as String? ?? ''),
      createdAt: $checkedConvert(
        'created_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      decidedAt: $checkedConvert(
        'decided_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
    );
    return val;
  },
  fieldKeyMap: const {
    'memberId': 'member_id',
    'memberName': 'member_name',
    'createdAt': 'created_at',
    'decidedAt': 'decided_at',
  },
);

WorkHours _$WorkHoursFromJson(Map<String, dynamic> json) => $checkedCreate(
  'WorkHours',
  json,
  ($checkedConvert) {
    final val = WorkHours(
      days: $checkedConvert('days', (v) => v as String? ?? ''),
      start: $checkedConvert('start', (v) => v as String? ?? ''),
      end: $checkedConvert('end', (v) => v as String? ?? ''),
      lateGraceMin: $checkedConvert(
        'late_grace_min',
        (v) => (v as num?)?.toInt(),
      ),
      breakAllowedMin: $checkedConvert(
        'break_allowed_min',
        (v) => (v as num?)?.toInt(),
      ),
      breakOkOverMin: $checkedConvert(
        'break_ok_over_min',
        (v) => (v as num?)?.toInt(),
      ),
      tellMemberOver: $checkedConvert('tell_member_over', (v) => v),
      fullDayHours: $checkedConvert('full_day_hours', (v) => v as num?),
      workingToday: $checkedConvert(
        'working_today',
        (v) => v as bool? ?? false,
      ),
      holidayToday: $checkedConvert('holiday_today', (v) => v as String?),
      leaveToday: $checkedConvert('leave_today', (v) => v),
    );
    return val;
  },
  fieldKeyMap: const {
    'lateGraceMin': 'late_grace_min',
    'breakAllowedMin': 'break_allowed_min',
    'breakOkOverMin': 'break_ok_over_min',
    'tellMemberOver': 'tell_member_over',
    'fullDayHours': 'full_day_hours',
    'workingToday': 'working_today',
    'holidayToday': 'holiday_today',
    'leaveToday': 'leave_today',
  },
);
