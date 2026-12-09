import 'package:json_annotation/json_annotation.dart';

part 'consent.g.dart';

/// Member notice consent for this session (core §4.5 `ConsentJSON`).
@JsonSerializable(createToJson: false)
final class Consent {
  const Consent({
    required this.needsAcceptance,
    this.currentVersion,
    this.version,
    this.acceptedAt,
    this.noticeUrl,
  });

  factory Consent.fromJson(Map<String, Object?> json) =>
      _$ConsentFromJson(json);

  /// The version this session accepted, or null.
  final String? version;
  final DateTime? acceptedAt;

  /// The version the member must accept now. Null only when the server has
  /// no member notice configured (then [needsAcceptance] is false).
  final String? currentVersion;

  /// True: show the notice and call `POST /api/member/consent/` before
  /// anything else (most member routes answer 403 `consent_required`).
  final bool needsAcceptance;

  /// e.g. `/legal/member-notice`.
  final String? noticeUrl;
}
