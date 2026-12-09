import 'package:json_annotation/json_annotation.dart';

part 'push.g.dart';

/// `PushSettings` (core §5.1), for `GET`/`PATCH /api/push/settings/` and the
/// `settings` of `PUT /api/push/device/`.
@JsonSerializable()
final class PushSettings {
  const PushSettings({
    this.enabled = false,
    this.kinds = const PushKinds(),
    this.quiet = const QuietHours(),
    this.preview = true,
  });

  factory PushSettings.fromJson(Map<String, Object?> json) =>
      _$PushSettingsFromJson(json);

  /// False when the server has no Firebase set up: the app relies on the
  /// live channel only.
  final bool enabled;
  final PushKinds kinds;
  final QuietHours quiet;

  /// "Show the message in notifications" (L40: on by default).
  final bool preview;

  Map<String, Object?> toJson() => _$PushSettingsToJson(this);
}

/// Which kinds push. Members: `alert` stays false and read-only until the
/// owner decides member PC alerts (core §5.1, member-api Q-M2).
@JsonSerializable()
final class PushKinds {
  const PushKinds({
    this.chat = true,
    this.task = true,
    this.approval = true,
    this.alert = false,
  });

  factory PushKinds.fromJson(Map<String, Object?> json) =>
      _$PushKindsFromJson(json);

  final bool chat;
  final bool task;
  final bool approval;
  final bool alert;

  Map<String, Object?> toJson() => _$PushKindsToJson(this);
}

/// Quiet hours (core §5.3). [start] / [end] are `HH:MM` in the company's
/// time zone and may cross midnight.
@JsonSerializable()
final class QuietHours {
  const QuietHours({this.mode = QuietMode.off, this.start, this.end});

  factory QuietHours.fromJson(Map<String, Object?> json) =>
      _$QuietHoursFromJson(json);

  @JsonKey(unknownEnumValue: QuietMode.off)
  final QuietMode mode;
  final String? start;
  final String? end;

  Map<String, Object?> toJson() => _$QuietHoursToJson(this);
}

@JsonEnum(fieldRename: FieldRename.snake)
enum QuietMode { workHours, custom, off }

/// `PUT /api/push/device/` answer: the row id and this caller's settings.
@JsonSerializable(createToJson: false)
final class PushRegistration {
  const PushRegistration({required this.id, this.settings});

  factory PushRegistration.fromJson(Map<String, Object?> json) =>
      _$PushRegistrationFromJson(json);

  final int id;
  final PushSettings? settings;
}
