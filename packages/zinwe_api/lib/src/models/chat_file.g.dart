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
      store: $checkedConvert('store', (v) => v as String? ?? 'pc'),
      drive: $checkedConvert(
        'drive',
        (v) => v == null
            ? null
            : FileDriveState.fromJson(v as Map<String, dynamic>),
      ),
      opens: $checkedConvert('opens', (v) => v as String? ?? ''),
      stateAt: $checkedConvert(
        'state_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      stoppedBy: $checkedConvert('stopped_by', (v) => v as String?),
    );
    return val;
  },
  fieldKeyMap: const {
    'batchId': 'batch_id',
    'durationS': 'duration_s',
    'thumbUrl': 'thumb_url',
    'createdAt': 'created_at',
    'expiresAt': 'expires_at',
    'stateAt': 'state_at',
    'stoppedBy': 'stopped_by',
  },
);

FileDriveState _$FileDriveStateFromJson(Map<String, dynamic> json) =>
    $checkedCreate('FileDriveState', json, ($checkedConvert) {
      final val = FileDriveState(
        state: $checkedConvert('state', (v) => v as String? ?? ''),
      );
      return val;
    });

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
      drive: $checkedConvert(
        'drive',
        (v) =>
            v == null ? null : DriveRules.fromJson(v as Map<String, dynamic>),
      ),
    );
    return val;
  },
  fieldKeyMap: const {'maxBytes': 'max_bytes', 'keepDays': 'keep_days'},
);

DriveRules _$DriveRulesFromJson(Map<String, dynamic> json) => $checkedCreate(
  'DriveRules',
  json,
  ($checkedConvert) {
    final val = DriveRules(
      connected: $checkedConvert('connected', (v) => v as bool? ?? false),
      mode: $checkedConvert('mode', (v) => v as String? ?? 'drive'),
      version: $checkedConvert('version', (v) => (v as num?)?.toInt() ?? 0),
      rules: $checkedConvert(
        'rules',
        (v) =>
            (v as List<dynamic>?)
                ?.map((e) => DriveRule.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
      ),
      neverDrive: $checkedConvert(
        'never_drive',
        (v) =>
            (v as List<dynamic>?)?.map((e) => e as String).toList() ?? const [],
      ),
      canHold: $checkedConvert('can_hold', (v) => v as bool? ?? false),
    );
    return val;
  },
  fieldKeyMap: const {'neverDrive': 'never_drive', 'canHold': 'can_hold'},
);

DriveRule _$DriveRuleFromJson(Map<String, dynamic> json) => $checkedCreate(
  'DriveRule',
  json,
  ($checkedConvert) {
    final val = DriveRule(
      kinds: $checkedConvert(
        'kinds',
        (v) =>
            (v as List<dynamic>?)?.map((e) => e as String).toList() ?? const [],
      ),
      overMb: $checkedConvert('over_mb', (v) => v as num?),
      then: $checkedConvert('then', (v) => v as String? ?? 'drive'),
    );
    return val;
  },
  fieldKeyMap: const {'overMb': 'over_mb'},
);

FileUpload _$FileUploadFromJson(Map<String, dynamic> json) => $checkedCreate(
  'FileUpload',
  json,
  ($checkedConvert) {
    final val = FileUpload(
      sessionUrl: $checkedConvert('session_url', (v) => v as String),
      expiresAt: $checkedConvert(
        'expires_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      chunkBytes: $checkedConvert(
        'chunk_bytes',
        (v) => (v as num?)?.toInt() ?? 8388608,
      ),
    );
    return val;
  },
  fieldKeyMap: const {
    'sessionUrl': 'session_url',
    'expiresAt': 'expires_at',
    'chunkBytes': 'chunk_bytes',
  },
);

FileSearchHit _$FileSearchHitFromJson(Map<String, dynamic> json) =>
    $checkedCreate('FileSearchHit', json, ($checkedConvert) {
      final val = FileSearchHit(
        file: $checkedConvert(
          'file',
          (v) => ChatFile.fromJson(v as Map<String, dynamic>),
        ),
        place: $checkedConvert(
          'place',
          (v) =>
              v == null ? null : FilePlace.fromJson(v as Map<String, dynamic>),
        ),
        sharedAt: $checkedConvert(
          'shared_at',
          (v) => v == null ? null : DateTime.parse(v as String),
        ),
      );
      return val;
    }, fieldKeyMap: const {'sharedAt': 'shared_at'});

FilePlace _$FilePlaceFromJson(Map<String, dynamic> json) =>
    $checkedCreate('FilePlace', json, ($checkedConvert) {
      final val = FilePlace(
        kind: $checkedConvert('kind', (v) => v as String? ?? ''),
        id: $checkedConvert('id', (v) => (v as num?)?.toInt()),
        name: $checkedConvert('name', (v) => v as String? ?? ''),
      );
      return val;
    });

LinkPreview _$LinkPreviewFromJson(Map<String, dynamic> json) =>
    $checkedCreate('LinkPreview', json, ($checkedConvert) {
      final val = LinkPreview(
        title: $checkedConvert('title', (v) => v as String? ?? ''),
        site: $checkedConvert('site', (v) => v as String? ?? ''),
        icon: $checkedConvert('icon', (v) => v as String? ?? ''),
      );
      return val;
    });
