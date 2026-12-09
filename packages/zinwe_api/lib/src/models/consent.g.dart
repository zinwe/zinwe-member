// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'consent.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Consent _$ConsentFromJson(Map<String, dynamic> json) => $checkedCreate(
  'Consent',
  json,
  ($checkedConvert) {
    final val = Consent(
      needsAcceptance: $checkedConvert('needs_acceptance', (v) => v as bool),
      currentVersion: $checkedConvert('current_version', (v) => v as String?),
      version: $checkedConvert('version', (v) => v as String?),
      acceptedAt: $checkedConvert(
        'accepted_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      noticeUrl: $checkedConvert('notice_url', (v) => v as String?),
    );
    return val;
  },
  fieldKeyMap: const {
    'needsAcceptance': 'needs_acceptance',
    'currentVersion': 'current_version',
    'acceptedAt': 'accepted_at',
    'noticeUrl': 'notice_url',
  },
);
