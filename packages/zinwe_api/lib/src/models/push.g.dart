// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'push.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PushSettings _$PushSettingsFromJson(Map<String, dynamic> json) =>
    $checkedCreate('PushSettings', json, ($checkedConvert) {
      final val = PushSettings(
        enabled: $checkedConvert('enabled', (v) => v as bool? ?? false),
        kinds: $checkedConvert(
          'kinds',
          (v) => v == null
              ? const PushKinds()
              : PushKinds.fromJson(v as Map<String, dynamic>),
        ),
        quiet: $checkedConvert(
          'quiet',
          (v) => v == null
              ? const QuietHours()
              : QuietHours.fromJson(v as Map<String, dynamic>),
        ),
        preview: $checkedConvert('preview', (v) => v as bool? ?? true),
      );
      return val;
    });

Map<String, dynamic> _$PushSettingsToJson(PushSettings instance) =>
    <String, dynamic>{
      'enabled': instance.enabled,
      'kinds': instance.kinds.toJson(),
      'quiet': instance.quiet.toJson(),
      'preview': instance.preview,
    };

PushKinds _$PushKindsFromJson(Map<String, dynamic> json) =>
    $checkedCreate('PushKinds', json, ($checkedConvert) {
      final val = PushKinds(
        chat: $checkedConvert('chat', (v) => v as bool? ?? true),
        task: $checkedConvert('task', (v) => v as bool? ?? true),
        approval: $checkedConvert('approval', (v) => v as bool? ?? true),
        alert: $checkedConvert('alert', (v) => v as bool? ?? false),
      );
      return val;
    });

Map<String, dynamic> _$PushKindsToJson(PushKinds instance) => <String, dynamic>{
  'chat': instance.chat,
  'task': instance.task,
  'approval': instance.approval,
  'alert': instance.alert,
};

QuietHours _$QuietHoursFromJson(Map<String, dynamic> json) =>
    $checkedCreate('QuietHours', json, ($checkedConvert) {
      final val = QuietHours(
        mode: $checkedConvert(
          'mode',
          (v) =>
              $enumDecodeNullable(
                _$QuietModeEnumMap,
                v,
                unknownValue: QuietMode.off,
              ) ??
              QuietMode.off,
        ),
        start: $checkedConvert('start', (v) => v as String?),
        end: $checkedConvert('end', (v) => v as String?),
      );
      return val;
    });

Map<String, dynamic> _$QuietHoursToJson(QuietHours instance) =>
    <String, dynamic>{
      'mode': _$QuietModeEnumMap[instance.mode]!,
      'start': ?instance.start,
      'end': ?instance.end,
    };

const _$QuietModeEnumMap = {
  QuietMode.workHours: 'work_hours',
  QuietMode.custom: 'custom',
  QuietMode.off: 'off',
};

PushRegistration _$PushRegistrationFromJson(Map<String, dynamic> json) =>
    $checkedCreate('PushRegistration', json, ($checkedConvert) {
      final val = PushRegistration(
        id: $checkedConvert('id', (v) => (v as num).toInt()),
        settings: $checkedConvert(
          'settings',
          (v) => v == null
              ? null
              : PushSettings.fromJson(v as Map<String, dynamic>),
        ),
      );
      return val;
    });
