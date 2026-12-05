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
}

enum UpdateAdvice { required, suggested, none }
