import 'package:json_annotation/json_annotation.dart';

part 'chat_file.g.dart';

/// A shared file (FileJSON, `z_chat/files.py` `file_json`). Before Drive the
/// server never stores the bytes (v1.5 rule): they stream from the sender's
/// PC through the relay while it is online. v1.8 (specs/v18.md §3.7.4) adds
/// where the file is kept ([store], [drive]) and how it opens ([opens]).
/// Member routes carry `/api/member/chat/files/…`. Never a Drive file id.
@JsonSerializable(createToJson: false)
final class ChatFile {
  const ChatFile({
    required this.id,
    this.name = '',
    this.size = 0,
    this.mime = '',
    this.kind = '',
    this.caption = '',
    this.risky = false,
    this.batchId,
    this.width,
    this.height,
    this.durationS,
    this.thumbUrl,
    this.sender,
    this.mine = false,
    this.available = false,
    this.state = '',
    this.createdAt,
    this.expiresAt,
    this.expired = false,
    this.chat,
    this.store = 'pc',
    this.drive,
    this.opens = '',
    this.stateAt,
    this.stoppedBy,
  });

  factory ChatFile.fromJson(Map<String, Object?> json) =>
      _$ChatFileFromJson(json);

  /// UUID.
  final String id;
  final String name;
  final int size;
  final String mime;
  final String kind;
  final String caption;

  /// A name that can run code on a PC (`.exe`, …): open with care.
  final bool risky;
  final String? batchId;
  final int? width;
  final int? height;
  final num? durationS;
  final String? thumbUrl;
  final FileSender? sender;
  final bool mine;
  final bool available;

  /// `ok`, `stopped`, `expired`, …
  final String state;
  final DateTime? createdAt;
  final DateTime? expiresAt;
  final bool expired;

  /// F7 only: where the file was sent (kept raw).
  final Map<String, Object?>? chat;

  /// `pc` (held by a PC or browser) or `drive` (the company's Google Drive).
  final String store;

  /// Null for a PC file; else where its Drive copy stands.
  final FileDriveState? drive;

  /// `anywhere` (a ready Drive file), `holder_online` (while the sender's PC
  /// is on) or `no`. Empty from a server before v1.8.
  final String opens;

  /// When [state] or the Drive state last changed (G3 "newer wins").
  final DateTime? stateAt;

  /// `sender` or `owner` once sharing stopped.
  final String? stoppedBy;

  /// Saved in the company's Google Drive ("on Google Drive" on the boards).
  bool get onDrive => store == 'drive';

  /// Still sending to Drive from the phone that registered it.
  bool get uploading => onDrive && drive?.state == 'uploading';

  /// A voice note (CHAT-04, core C46): a sound file with a length whose name
  /// ends in a voice note's extension.
  bool get isVoiceNote {
    final d = durationS;
    if (kind != 'audio' || d == null || d <= 0) return false;
    final dot = name.lastIndexOf('.');
    if (dot < 0) return false;
    return voiceNoteExtensions.contains(name.substring(dot + 1).toLowerCase());
  }

  /// The names a voice note may have (core C46).
  static const Set<String> voiceNoteExtensions = {
    'webm',
    'ogg',
    'oga',
    'opus',
    'm4a',
    'mp4',
  };
}

/// FileJSON `drive` (v18 §3.7.4): `uploading`, `ready`, `failed`,
/// `missing`, `off` or `requested`.
@JsonSerializable(createToJson: false)
final class FileDriveState {
  const FileDriveState({this.state = ''});

  factory FileDriveState.fromJson(Map<String, Object?> json) =>
      _$FileDriveStateFromJson(json);

  final String state;
}

@JsonSerializable(createToJson: false)
final class FileSender {
  const FileSender({this.name = '', this.firstName = ''});

  factory FileSender.fromJson(Map<String, Object?> json) =>
      _$FileSenderFromJson(json);

  final String name;
  final String firstName;
}

/// F4 `POST …/files/<uuid>/ticket/`: a relay link that lives 15 minutes.
@JsonSerializable(createToJson: false)
final class FileTicket {
  const FileTicket({
    required this.url,
    this.inlineUrl,
    this.statusUrl,
    this.expiresAt,
  });

  factory FileTicket.fromJson(Map<String, Object?> json) =>
      _$FileTicketFromJson(json);

  final String url;
  final String? inlineUrl;
  final String? statusUrl;
  final DateTime? expiresAt;
}

/// F1 `GET /api/member/chat/files/`: the file rules for this member.
@JsonSerializable(createToJson: false)
final class FilesInfo {
  const FilesInfo({
    this.allowed = false,
    this.maxBytes = 0,
    this.keepDays = 0,
    this.send = 'none',
    this.drive,
  });

  factory FilesInfo.fromJson(Map<String, Object?> json) =>
      _$FilesInfoFromJson(json);

  final bool allowed;
  final int maxBytes;
  final int keepDays;

  /// `none` (before Drive), `drive` or `here` (member-api Q-M1).
  final String send;

  /// v1.8 (v18 §3.5): the company's upload rules; null from an older
  /// server (then nothing goes to Drive).
  final DriveRules? drive;
}

/// The `drive` block of `GET {P}` (v18 §3.5). Each client keeps a copy of
/// the decision for its own sheet; the server's answer always wins.
@JsonSerializable(createToJson: false)
final class DriveRules {
  const DriveRules({
    this.connected = false,
    this.mode = 'drive',
    this.version = 0,
    this.rules = const [],
    this.neverDrive = const [],
    this.canHold = false,
  });

  factory DriveRules.fromJson(Map<String, Object?> json) =>
      _$DriveRulesFromJson(json);

  final bool connected;

  /// `drive`, `pc` or `ask`: the answer when no rule matches.
  final String mode;
  final int version;
  final List<DriveRule> rules;

  /// Places whose new files never go to Drive (`direct`, `private_task`).
  final List<String> neverDrive;

  /// A phone never keeps a file (always false for a member).
  final bool canHold;
}

/// One upload rule: files of [kinds] (empty = any) bigger than [overMb]
/// (null = any size) go to [then] (`drive`, `pc` or `ask`).
@JsonSerializable(createToJson: false)
final class DriveRule {
  const DriveRule({this.kinds = const [], this.overMb, this.then = 'drive'});

  factory DriveRule.fromJson(Map<String, Object?> json) =>
      _$DriveRuleFromJson(json);

  final List<String> kinds;
  final num? overMb;
  final String then;
}

/// `upload` of a register answer, and the F8 session answer (v18 §3.6): a
/// resumable Google upload session for this one file, for this one caller.
/// A credential for one upload: never log [sessionUrl], never show it.
@JsonSerializable(createToJson: false)
final class FileUpload {
  const FileUpload({
    required this.sessionUrl,
    this.expiresAt,
    this.chunkBytes = 8388608,
  });

  factory FileUpload.fromJson(Map<String, Object?> json) =>
      _$FileUploadFromJson(json);

  final String sessionUrl;
  final DateTime? expiresAt;

  /// A multiple of 256 KiB.
  final int chunkBytes;

  @override
  String toString() => 'FileUpload(…)';
}

/// F2 `POST /api/member/chat/files/` answer: the FileJSON, plus [upload]
/// when the phone must send the bytes to Google.
final class RegisteredFile {
  const RegisteredFile({required this.file, this.upload});

  final ChatFile file;
  final FileUpload? upload;
}

/// One F9 search row (v18 §3.8): a Drive file the member may open and the
/// newest place they can see it in.
@JsonSerializable(createToJson: false)
final class FileSearchHit {
  const FileSearchHit({required this.file, this.place, this.sharedAt});

  factory FileSearchHit.fromJson(Map<String, Object?> json) =>
      _$FileSearchHitFromJson(json);

  final ChatFile file;
  final FilePlace? place;
  final DateTime? sharedAt;
}

/// Where a found file was shared: `group`, `direct`, `admin`, `task`, …
@JsonSerializable(createToJson: false)
final class FilePlace {
  const FilePlace({this.kind = '', this.id, this.name = ''});

  factory FilePlace.fromJson(Map<String, Object?> json) =>
      _$FilePlaceFromJson(json);

  final String kind;
  final int? id;
  final String name;
}

/// Where a file is registered to go (v18 §3.6 `target`). The server checks
/// the caller may post there (else 404).
final class FileTarget {
  const FileTarget._(this.kind, this.id, {this.personal});

  /// A group chat, or a direct chat (both by conversation id).
  const FileTarget.group(int id) : this._('group', id);
  const FileTarget.direct(int id) : this._('direct', id);

  /// The member's chat with the owner (`id` null for a member).
  const FileTarget.admin() : this._('admin', null);
  const FileTarget.task(int id) : this._('task', id);

  /// Files picked on the add-task sheet before the task exists.
  const FileTarget.newTask({required bool personal})
    : this._('new_task', null, personal: personal);

  final String kind;
  final int? id;
  final bool? personal;

  Map<String, Object?> toJson() => kind == 'new_task'
      ? {'kind': kind, 'personal': personal}
      : {'kind': kind, 'id': id};

  static FileTarget? fromJson(Object? json) {
    if (json is! Map) return null;
    final kind = json['kind'];
    final id = json['id'];
    return switch (kind) {
      'group' when id is int => FileTarget.group(id),
      'direct' when id is int => FileTarget.direct(id),
      'admin' => const FileTarget.admin(),
      'task' when id is int => FileTarget.task(id),
      'new_task' => FileTarget.newTask(personal: json['personal'] == true),
      _ => null,
    };
  }

  @override
  bool operator ==(Object other) =>
      other is FileTarget &&
      other.kind == kind &&
      other.id == id &&
      other.personal == personal;

  @override
  int get hashCode => Object.hash(kind, id, personal);
}

/// C43 `GET /api/chat/preview/?url=`: a link card's title, site and icon
/// (`data:` image URI or "").
@JsonSerializable(createToJson: false)
final class LinkPreview {
  const LinkPreview({this.title = '', this.site = '', this.icon = ''});

  factory LinkPreview.fromJson(Map<String, Object?> json) =>
      _$LinkPreviewFromJson(json);

  final String title;
  final String site;
  final String icon;
}
