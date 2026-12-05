import 'package:json_annotation/json_annotation.dart';

part 'member_session.g.dart';

/// One signed-in phone or browser (core §4.1 `SessionJSON`).
@JsonSerializable(createToJson: false)
final class MemberSession {
  const MemberSession({
    required this.id,
    this.app,
    this.platform,
    this.deviceName,
    this.appVersion,
    this.signedInAt,
    this.lastUsedAt,
    this.current = false,
  });

  factory MemberSession.fromJson(Map<String, Object?> json) =>
      _$MemberSessionFromJson(json);

  /// Session UUID; used by `DELETE /api/member/sessions/<uuid>/`.
  final String id;
  final String? app;
  final String? platform;
  final String? deviceName;
  final String? appVersion;
  final DateTime? signedInAt;
  final DateTime? lastUsedAt;

  /// True for the session making the call. Absent in owner views.
  final bool current;
}
