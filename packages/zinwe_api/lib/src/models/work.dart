import 'package:json_annotation/json_annotation.dart';

part 'work.g.dart';

/// W1 `GET /api/member/work/today/` (member-api §4.1, v2.0).
@JsonSerializable(createToJson: false)
final class WorkToday {
  const WorkToday({
    this.date,
    this.serverTime,
    this.offlineAfterS = 180,
    this.pc,
    this.day,
    this.log = const [],
    this.asks = const [],
    this.health = const [],
    this.alerts,
  });

  factory WorkToday.fromJson(Map<String, Object?> json) =>
      _$WorkTodayFromJson(json);

  /// `YYYY-MM-DD` in the company's time zone.
  final String? date;
  final DateTime? serverTime;
  final int offlineAfterS;

  /// The PC that owns today, or null ("No PC linked").
  final WorkPc? pc;

  /// Null when the plan has no work hours.
  final WorkDay? day;
  final List<WorkLogRow> log;
  final List<WorkAsk> asks;
  final List<WorkHealth> health;

  /// Q-M2: null under option A; a list under B (kept raw until then).
  final List<Map<String, Object?>>? alerts;
}

@JsonSerializable(createToJson: false)
final class WorkPc {
  const WorkPc({
    required this.id,
    this.name = '',
    this.online = false,
    this.lastSeenAt,
    this.updateNeeded = false,
    this.consent = '',
  });

  factory WorkPc.fromJson(Map<String, Object?> json) => _$WorkPcFromJson(json);

  final int id;

  /// Hostname.
  final String name;

  /// At [WorkToday.serverTime]; clients recompute it from [lastSeenAt].
  final bool online;
  final DateTime? lastSeenAt;
  final bool updateNeeded;
  final String consent;
}

@JsonSerializable(createToJson: false)
final class WorkDay {
  const WorkDay({
    this.state = '',
    this.since,
    this.workedSeconds = 0,
    this.breakSeconds = 0,
    this.breaks = 0,
    this.workingToday = false,
    this.holidayToday,
    this.leaveToday,
  });

  factory WorkDay.fromJson(Map<String, Object?> json) =>
      _$WorkDayFromJson(json);

  /// `working`, `on_break`, `logged_out`, …
  final String state;
  final DateTime? since;
  final int workedSeconds;
  final int breakSeconds;
  final int breaks;
  final bool workingToday;
  final String? holidayToday;
  final Object? leaveToday;
}

@JsonSerializable(createToJson: false)
final class WorkLogRow {
  const WorkLogRow({
    required this.id,
    this.state = '',
    this.at,
    this.reason = '',
    this.note = '',
    this.approval = '',
    this.decisionNote = '',
  });

  factory WorkLogRow.fromJson(Map<String, Object?> json) =>
      _$WorkLogRowFromJson(json);

  final int id;
  final String state;
  final DateTime? at;
  final String reason;
  final String note;

  /// `pending`, `approved`, `denied` or empty.
  final String approval;
  final String decisionNote;
}

/// A phone ask for a break or log-out (W2, member-api §4.2).
@JsonSerializable(createToJson: false)
final class WorkAsk {
  const WorkAsk({
    required this.id,
    this.kind = '',
    this.state = '',
    this.at,
    this.reason = '',
    this.note = '',
  });

  factory WorkAsk.fromJson(Map<String, Object?> json) =>
      _$WorkAskFromJson(json);

  final int id;

  /// `break` or `logout`.
  final String kind;

  /// `pending`, `applied`, `expired`, `refused`.
  final String state;
  final DateTime? at;
  final String reason;
  final String note;
}

@JsonSerializable(createToJson: false)
final class WorkHealth {
  const WorkHealth({this.kind = '', this.title = ''});

  factory WorkHealth.fromJson(Map<String, Object?> json) =>
      _$WorkHealthFromJson(json);

  /// `pc_offline`, `update_needed`, `consent_pending`, `usb_read_only`.
  final String kind;
  final String title;
}

/// A leave day (`leave_json`, member-api L1–L2).
@JsonSerializable(createToJson: false)
final class Leave {
  const Leave({
    required this.id,
    this.memberId,
    this.memberName = '',
    this.date,
    this.half = '',
    this.status = '',
    this.note = '',
    this.createdAt,
    this.decidedAt,
  });

  factory Leave.fromJson(Map<String, Object?> json) => _$LeaveFromJson(json);

  final int id;
  final int? memberId;
  final String memberName;

  /// `YYYY-MM-DD`.
  final String? date;
  final String half;
  final String status;
  final String note;
  final DateTime? createdAt;
  final DateTime? decidedAt;
}

/// P4 `GET /api/member/me/hours/` (read only; fields of `WIRE_FIELDS`).
@JsonSerializable(createToJson: false)
final class WorkHours {
  const WorkHours({
    this.days = '',
    this.start = '',
    this.end = '',
    this.lateGraceMin,
    this.breakAllowedMin,
    this.breakOkOverMin,
    this.tellMemberOver,
    this.fullDayHours,
    this.workingToday = false,
    this.holidayToday,
    this.leaveToday,
  });

  factory WorkHours.fromJson(Map<String, Object?> json) =>
      _$WorkHoursFromJson(json);

  /// Seven `0`/`1` flags, Monday first.
  final String days;

  /// `HH:MM`.
  final String start;
  final String end;
  final int? lateGraceMin;
  final int? breakAllowedMin;
  final int? breakOkOverMin;
  final Object? tellMemberOver;
  final num? fullDayHours;
  final bool workingToday;
  final String? holidayToday;
  final Object? leaveToday;
}
