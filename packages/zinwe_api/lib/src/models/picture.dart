import 'package:json_annotation/json_annotation.dart';

part 'picture.g.dart';

/// A member's picture (`picture_payload`, `z_devices/pictures.py`): an avatar
/// key, or an uploaded photo with its URL. Null in a payload = initials.
@JsonSerializable(createToJson: false)
final class MemberPicture {
  const MemberPicture({
    this.kind = PictureKind.unknown,
    this.key,
    this.url,
    this.updatedAt,
  });

  factory MemberPicture.fromJson(Map<String, Object?> json) =>
      _$MemberPictureFromJson(json);

  @JsonKey(unknownEnumValue: PictureKind.unknown)
  final PictureKind kind;

  /// The avatar key when [kind] is avatar.
  final String? key;

  /// Root-relative or absolute photo URL when [kind] is photo.
  final String? url;
  final DateTime? updatedAt;
}

enum PictureKind { avatar, photo, unknown }
