// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sign_in_steps.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CodeRequested _$CodeRequestedFromJson(Map<String, dynamic> json) =>
    $checkedCreate('CodeRequested', json, ($checkedConvert) {
      final val = CodeRequested(
        detail: $checkedConvert('detail', (v) => v as String?),
        retryAfter: $checkedConvert('retry_after', (v) => (v as num?)?.toInt()),
      );
      return val;
    }, fieldKeyMap: const {'retryAfter': 'retry_after'});

CompanyChoice _$CompanyChoiceFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      'CompanyChoice',
      json,
      ($checkedConvert) {
        final val = CompanyChoice(
          memberId: $checkedConvert('member_id', (v) => (v as num).toInt()),
          companyName: $checkedConvert(
            'company',
            (v) => v as String,
            readValue: _readCompanyName,
          ),
          ownerFirstName: $checkedConvert(
            'owner_first_name',
            (v) => v as String?,
          ),
        );
        return val;
      },
      fieldKeyMap: const {
        'memberId': 'member_id',
        'companyName': 'company',
        'ownerFirstName': 'owner_first_name',
      },
    );

VerifyChooseCompany _$VerifyChooseCompanyFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      'VerifyChooseCompany',
      json,
      ($checkedConvert) {
        final val = VerifyChooseCompany(
          choose: $checkedConvert(
            'choose',
            (v) => (v as List<dynamic>)
                .map((e) => CompanyChoice.fromJson(e as Map<String, dynamic>))
                .toList(),
          ),
          pickToken: $checkedConvert('pick_token', (v) => v as String),
          expiresIn: $checkedConvert(
            'expires_in',
            (v) => (v as num?)?.toInt() ?? 300,
          ),
        );
        return val;
      },
      fieldKeyMap: const {'pickToken': 'pick_token', 'expiresIn': 'expires_in'},
    );
