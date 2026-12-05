import 'package:json_annotation/json_annotation.dart';

part 'member_profile.g.dart';

/// The signed-in member (core §4.1 `SignedIn.member`).
@JsonSerializable(createToJson: false)
final class MemberProfile {
  const MemberProfile({
    required this.id,
    required this.name,
    this.email,
    this.role,
    this.pictureUrl,
  });

  factory MemberProfile.fromJson(Map<String, Object?> json) =>
      _$MemberProfileFromJson(json);

  final int id;
  final String name;
  final String? email;
  final String? role;

  /// Path on the API host, e.g. `/api/devices/pictures/…jpg`.
  final String? pictureUrl;
}

/// The member's company (core §4.1 `SignedIn.company`).
@JsonSerializable(createToJson: false)
final class CompanySummary {
  const CompanySummary({required this.name, this.ownerFirstName});

  factory CompanySummary.fromJson(Map<String, Object?> json) =>
      _$CompanySummaryFromJson(json);

  final String name;
  final String? ownerFirstName;
}
