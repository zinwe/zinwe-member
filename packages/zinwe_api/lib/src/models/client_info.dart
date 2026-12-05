import 'package:json_annotation/json_annotation.dart';

part 'client_info.g.dart';

/// Sent with verify and select so the server can list this phone among the
/// member's sessions (core §4.1 `ClientInfo`).
@JsonSerializable(createFactory: false)
final class ClientInfo {
  const ClientInfo({
    required this.app,
    required this.platform,
    required this.deviceName,
    required this.osVersion,
    required this.appVersion,
    required this.installId,
  });

  /// `zinwe` for the member app.
  final String app;

  /// `android`.
  final String platform;

  /// e.g. `Pixel 8`.
  final String deviceName;

  /// e.g. `Android 15`.
  final String osVersion;

  /// e.g. `1.7.0`.
  final String appVersion;

  /// A random UUID made once per install and kept on the phone.
  final String installId;

  Map<String, Object?> toJson() => _$ClientInfoToJson(this);
}
