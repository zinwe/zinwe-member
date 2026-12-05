import 'package:json_annotation/json_annotation.dart';

import 'consent.dart';
import 'member_profile.dart';
import 'member_session.dart';

part 'member_me.g.dart';

/// `GET /api/member/me/` (core §4.3). Every switch defaults to "off" when the
/// server doesn't send it yet, so an older backend never unlocks a feature.
@JsonSerializable(createToJson: false)
final class MemberMe {
  const MemberMe({
    required this.member,
    required this.company,
    required this.session,
    required this.consent,
    this.features = const [],
    this.push = const PushState(),
    this.filesSend = FilesSend.none,
    this.workTab = const WorkTab(),
  });

  factory MemberMe.fromJson(Map<String, Object?> json) =>
      _$MemberMeFromJson(json);

  final MemberProfile member;
  final CompanySummary company;
  final MemberSession session;
  final Consent consent;

  /// Plan modules, e.g. `team_chat`.
  final List<String> features;
  final PushState push;

  @JsonKey(unknownEnumValue: FilesSend.none)
  final FilesSend filesSend;
  final WorkTab workTab;
}

/// Whether this member may send files from the phone (core §4.3).
enum FilesSend { none, drive, here }

@JsonSerializable(createToJson: false)
final class PushState {
  const PushState({this.enabled = false});

  factory PushState.fromJson(Map<String, Object?> json) =>
      _$PushStateFromJson(json);

  final bool enabled;
}

@JsonSerializable(createToJson: false)
final class WorkTab {
  const WorkTab({this.enabled = false, this.alerts = false, this.ask = false});

  factory WorkTab.fromJson(Map<String, Object?> json) =>
      _$WorkTabFromJson(json);

  final bool enabled;
  final bool alerts;
  final bool ask;
}
