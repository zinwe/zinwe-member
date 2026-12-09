// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'member_profile.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

MemberProfile _$MemberProfileFromJson(Map<String, dynamic> json) =>
    $checkedCreate('MemberProfile', json, ($checkedConvert) {
      final val = MemberProfile(
        id: $checkedConvert('id', (v) => (v as num).toInt()),
        name: $checkedConvert('name', (v) => v as String),
        email: $checkedConvert('email', (v) => v as String?),
        role: $checkedConvert('role', (v) => v as String?),
        pictureUrl: $checkedConvert('picture_url', (v) => v as String?),
        picture: $checkedConvert(
          'picture',
          (v) => v == null
              ? null
              : MemberPicture.fromJson(v as Map<String, dynamic>),
        ),
      );
      return val;
    }, fieldKeyMap: const {'pictureUrl': 'picture_url'});

CompanySummary _$CompanySummaryFromJson(Map<String, dynamic> json) =>
    $checkedCreate('CompanySummary', json, ($checkedConvert) {
      final val = CompanySummary(
        name: $checkedConvert('name', (v) => v as String),
        ownerFirstName: $checkedConvert(
          'owner_first_name',
          (v) => v as String?,
        ),
      );
      return val;
    }, fieldKeyMap: const {'ownerFirstName': 'owner_first_name'});
