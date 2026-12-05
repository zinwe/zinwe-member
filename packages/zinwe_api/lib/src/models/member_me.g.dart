// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'member_me.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

MemberMe _$MemberMeFromJson(Map<String, dynamic> json) => $checkedCreate(
  'MemberMe',
  json,
  ($checkedConvert) {
    final val = MemberMe(
      member: $checkedConvert(
        'member',
        (v) => MemberProfile.fromJson(v as Map<String, dynamic>),
      ),
      company: $checkedConvert(
        'company',
        (v) => CompanySummary.fromJson(v as Map<String, dynamic>),
      ),
      session: $checkedConvert(
        'session',
        (v) => MemberSession.fromJson(v as Map<String, dynamic>),
      ),
      consent: $checkedConvert(
        'consent',
        (v) => Consent.fromJson(v as Map<String, dynamic>),
      ),
      features: $checkedConvert(
        'features',
        (v) =>
            (v as List<dynamic>?)?.map((e) => e as String).toList() ?? const [],
      ),
      push: $checkedConvert(
        'push',
        (v) => v == null
            ? const PushState()
            : PushState.fromJson(v as Map<String, dynamic>),
      ),
      filesSend: $checkedConvert(
        'files_send',
        (v) =>
            $enumDecodeNullable(
              _$FilesSendEnumMap,
              v,
              unknownValue: FilesSend.none,
            ) ??
            FilesSend.none,
      ),
      workTab: $checkedConvert(
        'work_tab',
        (v) => v == null
            ? const WorkTab()
            : WorkTab.fromJson(v as Map<String, dynamic>),
      ),
    );
    return val;
  },
  fieldKeyMap: const {'filesSend': 'files_send', 'workTab': 'work_tab'},
);

const _$FilesSendEnumMap = {
  FilesSend.none: 'none',
  FilesSend.drive: 'drive',
  FilesSend.here: 'here',
};

PushState _$PushStateFromJson(Map<String, dynamic> json) =>
    $checkedCreate('PushState', json, ($checkedConvert) {
      final val = PushState(
        enabled: $checkedConvert('enabled', (v) => v as bool? ?? false),
      );
      return val;
    });

WorkTab _$WorkTabFromJson(Map<String, dynamic> json) =>
    $checkedCreate('WorkTab', json, ($checkedConvert) {
      final val = WorkTab(
        enabled: $checkedConvert('enabled', (v) => v as bool? ?? false),
        alerts: $checkedConvert('alerts', (v) => v as bool? ?? false),
        ask: $checkedConvert('ask', (v) => v as bool? ?? false),
      );
      return val;
    });
