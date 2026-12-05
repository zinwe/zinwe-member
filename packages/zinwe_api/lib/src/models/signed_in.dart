import 'package:json_annotation/json_annotation.dart';

import 'consent.dart';
import 'member_profile.dart';
import 'member_session.dart';

part 'signed_in.g.dart';

/// A successful member sign-in (core §4.1 `SignedIn`).
///
/// [token] (`zm_…`) is shown once: store it in secure storage straight away
/// and never log it.
@JsonSerializable(createToJson: false)
final class SignedIn {
  const SignedIn({
    required this.token,
    required this.session,
    required this.member,
    required this.company,
    required this.consent,
  });

  factory SignedIn.fromJson(Map<String, Object?> json) =>
      _$SignedInFromJson(json);

  final String token;
  final MemberSession session;
  final MemberProfile member;
  final CompanySummary company;
  final Consent consent;

  @override
  String toString() => 'SignedIn(member: ${member.id}, session: ${session.id})';
}
