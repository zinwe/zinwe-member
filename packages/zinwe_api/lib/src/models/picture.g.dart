// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'picture.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

MemberPicture _$MemberPictureFromJson(Map<String, dynamic> json) =>
    $checkedCreate('MemberPicture', json, ($checkedConvert) {
      final val = MemberPicture(
        kind: $checkedConvert(
          'kind',
          (v) =>
              $enumDecodeNullable(
                _$PictureKindEnumMap,
                v,
                unknownValue: PictureKind.unknown,
              ) ??
              PictureKind.unknown,
        ),
        key: $checkedConvert('key', (v) => v as String?),
        url: $checkedConvert('url', (v) => v as String?),
        updatedAt: $checkedConvert(
          'updated_at',
          (v) => v == null ? null : DateTime.parse(v as String),
        ),
      );
      return val;
    }, fieldKeyMap: const {'updatedAt': 'updated_at'});

const _$PictureKindEnumMap = {
  PictureKind.avatar: 'avatar',
  PictureKind.photo: 'photo',
  PictureKind.unknown: 'unknown',
};
