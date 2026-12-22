// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_version_info.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AppVersionInfo _$AppVersionInfoFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      'AppVersionInfo',
      json,
      ($checkedConvert) {
        final val = AppVersionInfo(
          app: $checkedConvert('app', (v) => v as String?),
          platform: $checkedConvert('platform', (v) => v as String?),
          minVersion: $checkedConvert('min_version', (v) => v as String?),
          latestVersion: $checkedConvert('latest_version', (v) => v as String?),
          update: $checkedConvert(
            'update',
            (v) =>
                $enumDecodeNullable(
                  _$UpdateAdviceEnumMap,
                  v,
                  unknownValue: UpdateAdvice.none,
                ) ??
                UpdateAdvice.none,
          ),
          storeUrl: $checkedConvert('store_url', (v) => v as String?),
          message: $checkedConvert('message', (v) => v as String?),
          chatClientRefDedupe: $checkedConvert(
            'chat_client_ref_dedupe',
            (v) => v == null ? false : _onlyTrue(v),
          ),
        );
        return val;
      },
      fieldKeyMap: const {
        'minVersion': 'min_version',
        'latestVersion': 'latest_version',
        'storeUrl': 'store_url',
        'chatClientRefDedupe': 'chat_client_ref_dedupe',
      },
    );

const _$UpdateAdviceEnumMap = {
  UpdateAdvice.required: 'required',
  UpdateAdvice.suggested: 'suggested',
  UpdateAdvice.none: 'none',
};
