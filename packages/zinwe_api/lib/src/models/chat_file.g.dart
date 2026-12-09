// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'chat_file.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ChatFile _$ChatFileFromJson(Map<String, dynamic> json) => $checkedCreate(
  'ChatFile',
  json,
  ($checkedConvert) {
    final val = ChatFile(
      id: $checkedConvert('id', (v) => v as String),
      name: $checkedConvert('name', (v) => v as String? ?? ''),
      size: $checkedConvert('size', (v) => (v as num?)?.toInt() ?? 0),
      mime: $checkedConvert('mime', (v) => v as String? ?? ''),
      kind: $checkedConvert('kind', (v) => v as String? ?? ''),
      caption: $checkedConvert('caption', (v) => v as String? ?? ''),
      risky: $checkedConvert('risky', (v) => v as bool? ?? false),
      batchId: $checkedConvert('batch_id', (v) => v as String?),
      width: $checkedConvert('width', (v) => (v as num?)?.toInt()),
      height: $checkedConvert('height', (v) => (v as num?)?.toInt()),
      durationS: $checkedConvert('duration_s', (v) => v as num?),
      thumbUrl: $checkedConvert('thumb_url', (v) => v as String?),
      sender: $checkedConvert(
        'sender',
        (v) =>
            v == null ? null : FileSender.fromJson(v as Map<String, dynamic>),
      ),
      mine: $checkedConvert('mine', (v) => v as bool? ?? false),
      available: $checkedConvert('available', (v) => v as bool? ?? false),
      state: $checkedConvert('state', (v) => v as String? ?? ''),
      createdAt: $checkedConvert(
        'created_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      expiresAt: $checkedConvert(
        'expires_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      expired: $checkedConvert('expired', (v) => v as bool? ?? false),
      chat: $checkedConvert('chat', (v) => v as Map<String, dynamic>?),
    );
    return val;
  },
  fieldKeyMap: const {
    'batchId': 'batch_id',
    'durationS': 'duration_s',
    'thumbUrl': 'thumb_url',
    'createdAt': 'created_at',
    'expiresAt': 'expires_at',
  },
);

FileSender _$FileSenderFromJson(Map<String, dynamic> json) =>
    $checkedCreate('FileSender', json, ($checkedConvert) {
      final val = FileSender(
        name: $checkedConvert('name', (v) => v as String? ?? ''),
        firstName: $checkedConvert('first_name', (v) => v as String? ?? ''),
      );
      return val;
    }, fieldKeyMap: const {'firstName': 'first_name'});

FileTicket _$FileTicketFromJson(Map<String, dynamic> json) => $checkedCreate(
  'FileTicket',
  json,
  ($checkedConvert) {
    final val = FileTicket(
      url: $checkedConvert('url', (v) => v as String),
      inlineUrl: $checkedConvert('inline_url', (v) => v as String?),
      statusUrl: $checkedConvert('status_url', (v) => v as String?),
      expiresAt: $checkedConvert(
        'expires_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
    );
    return val;
  },
  fieldKeyMap: const {
    'inlineUrl': 'inline_url',
    'statusUrl': 'status_url',
    'expiresAt': 'expires_at',
  },
);

FilesInfo _$FilesInfoFromJson(Map<String, dynamic> json) => $checkedCreate(
  'FilesInfo',
  json,
  ($checkedConvert) {
    final val = FilesInfo(
      allowed: $checkedConvert('allowed', (v) => v as bool? ?? false),
      maxBytes: $checkedConvert('max_bytes', (v) => (v as num?)?.toInt() ?? 0),
      keepDays: $checkedConvert('keep_days', (v) => (v as num?)?.toInt() ?? 0),
      send: $checkedConvert('send', (v) => v as String? ?? 'none'),
    );
    return val;
  },
  fieldKeyMap: const {'maxBytes': 'max_bytes', 'keepDays': 'keep_days'},
);
