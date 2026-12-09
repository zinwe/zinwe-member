import 'package:json_annotation/json_annotation.dart';

import 'signed_in.dart';

part 'sign_in_steps.g.dart';

/// Answer to step 1, `POST /api/member/auth/code/` (core §4.1). Always the
/// same answer whether or not the email belongs to a member.
@JsonSerializable(createToJson: false)
final class CodeRequested {
  const CodeRequested({this.detail, this.retryAfter});

  factory CodeRequested.fromJson(Map<String, Object?> json) =>
      _$CodeRequestedFromJson(json);

  final String? detail;

  /// Seconds before "Send again" may be used.
  final int? retryAfter;
}

/// One company to pick when an email belongs to several (core §4.1 step 2).
@JsonSerializable(createToJson: false)
final class CompanyChoice {
  const CompanyChoice({
    required this.memberId,
    required this.companyName,
    this.ownerFirstName,
  });

  factory CompanyChoice.fromJson(Map<String, Object?> json) =>
      _$CompanyChoiceFromJson(json);

  final int memberId;

  /// The company name. be-core (K2, `z_apps/views.py` `VerifyView`) sends a
  /// plain string; an object with `name` is read too, so a later server that
  /// sends `{name, …}` still works.
  @JsonKey(name: 'company', readValue: _readCompanyName)
  final String companyName;

  final String? ownerFirstName;
}

Object? _readCompanyName(Map<dynamic, dynamic> json, String key) {
  final value = json[key];
  if (value is Map<dynamic, dynamic>) return value['name'];
  return value;
}

/// Answer to step 2, `POST /api/member/auth/verify/`: signed in, or a list
/// of companies to pick from with [VerifyChooseCompany.pickToken].
sealed class VerifyResult {
  const VerifyResult();

  /// Picks the variant by the presence of `choose` (core §4.1).
  static VerifyResult fromJson(Map<String, Object?> json) =>
      json.containsKey('choose')
      ? VerifyChooseCompany.fromJson(json)
      : VerifySignedIn(SignedIn.fromJson(json));
}

final class VerifySignedIn extends VerifyResult {
  const VerifySignedIn(this.signedIn);

  final SignedIn signedIn;
}

@JsonSerializable(createToJson: false)
final class VerifyChooseCompany extends VerifyResult {
  const VerifyChooseCompany({
    required this.choose,
    required this.pickToken,
    this.expiresIn = 300,
  });

  factory VerifyChooseCompany.fromJson(Map<String, Object?> json) =>
      _$VerifyChooseCompanyFromJson(json);

  final List<CompanyChoice> choose;

  /// Single use, valid for [expiresIn] seconds; send it to `select`.
  final String pickToken;
  final int expiresIn;
}
