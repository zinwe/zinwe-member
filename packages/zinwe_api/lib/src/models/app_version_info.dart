import 'package:json_annotation/json_annotation.dart';

part 'app_version_info.g.dart';

/// `GET /api/app/version/` (core §6).
@JsonSerializable(createToJson: false)
final class AppVersionInfo {
  const AppVersionInfo({
    this.app,
    this.platform,
    this.minVersion,
    this.latestVersion,
    this.update = UpdateAdvice.none,
    this.storeUrl,
    this.message,
    this.chatClientRefDedupe = false,
  });

  factory AppVersionInfo.fromJson(Map<String, Object?> json) =>
      _$AppVersionInfoFromJson(json);

  final String? app;
  final String? platform;
  final String? minVersion;
  final String? latestVersion;

  @JsonKey(unknownEnumValue: UpdateAdvice.none)
  final UpdateAdvice update;
  final String? storeUrl;
  final String? message;

  /// The server de-duplicates a chat line POST that repeats its
  /// `client_ref` (core C49, DECISIONS L78(1)). False on servers that don't
  /// say so: a line whose answer was lost is then read back before a retry.
  @JsonKey(fromJson: _onlyTrue)
  final bool chatClientRefDedupe;
}

/// A capability flag counts only as a real `true`; anything else (absent,
/// a string, null) is off, and never breaks the version check.
bool _onlyTrue(Object? value) => value == true;

enum UpdateAdvice { required, suggested, none }
