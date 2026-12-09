import 'package:json_annotation/json_annotation.dart';

part 'chat_file.g.dart';

/// A shared file (FileJSON, `z_chat/files.py` `file_json`). The server never
/// stores the bytes (v1.5 rule): they stream from the sender's PC through the
/// relay while it is online. Member routes carry `/api/member/chat/files/…`.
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
  });

  factory FilesInfo.fromJson(Map<String, Object?> json) =>
      _$FilesInfoFromJson(json);

  final bool allowed;
  final int maxBytes;
  final int keepDays;

  /// `none` (before Drive), `drive` or `here` (member-api Q-M1).
  final String send;
}
