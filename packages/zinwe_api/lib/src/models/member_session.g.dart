// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'member_session.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

MemberSession _$MemberSessionFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      'MemberSession',
      json,
      ($checkedConvert) {
        final val = MemberSession(
          id: $checkedConvert('id', (v) => v as String),
          app: $checkedConvert('app', (v) => v as String?),
          platform: $checkedConvert('platform', (v) => v as String?),
          deviceName: $checkedConvert('device_name', (v) => v as String?),
          appVersion: $checkedConvert('app_version', (v) => v as String?),
          signedInAt: $checkedConvert(
            'signed_in_at',
            (v) => v == null ? null : DateTime.parse(v as String),
          ),
          lastUsedAt: $checkedConvert(
            'last_used_at',
            (v) => v == null ? null : DateTime.parse(v as String),
          ),
          current: $checkedConvert('current', (v) => v as bool? ?? false),
        );
        return val;
      },
      fieldKeyMap: const {
        'deviceName': 'device_name',
        'appVersion': 'app_version',
        'signedInAt': 'signed_in_at',
        'lastUsedAt': 'last_used_at',
      },
    );
