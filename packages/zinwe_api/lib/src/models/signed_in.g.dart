// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'signed_in.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SignedIn _$SignedInFromJson(Map<String, dynamic> json) =>
    $checkedCreate('SignedIn', json, ($checkedConvert) {
      final val = SignedIn(
        token: $checkedConvert('token', (v) => v as String),
        session: $checkedConvert(
          'session',
          (v) => MemberSession.fromJson(v as Map<String, dynamic>),
        ),
        member: $checkedConvert(
          'member',
          (v) => MemberProfile.fromJson(v as Map<String, dynamic>),
        ),
        company: $checkedConvert(
          'company',
          (v) => CompanySummary.fromJson(v as Map<String, dynamic>),
        ),
        consent: $checkedConvert(
          'consent',
          (v) => Consent.fromJson(v as Map<String, dynamic>),
        ),
      );
      return val;
    });
