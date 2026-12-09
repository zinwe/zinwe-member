import '../client/zinwe_http.dart';
import '../models/parse.dart';
import '../models/picture.dart';
import '../models/work.dart';

/// The member's own profile bits (member-api §3 P1–P6).
final class MemberProfileApi {
  const MemberProfileApi(this._http);

  final ZinweHttp _http;

  static const String _picture = '/api/member/me/picture/';

  /// P1: the current picture; null = initials.
  Future<MemberPicture?> picture() async {
    final res = await _http.get(_picture);
    return parseObject(res.data, _readPicture);
  }

  /// P2 (JSON form): picks one of the built-in avatars.
  Future<MemberPicture?> setAvatar(String key) async {
    final res = await _http.put(_picture, body: {'kind': 'avatar', 'key': key});
    return parseObject(res.data, _readPicture);
  }

  /// P3: back to initials.
  Future<void> clearPicture() => _http.delete(_picture);

  /// P4 (v2.0): working hours set by the owner (read only).
  Future<WorkHours> hours() async {
    final res = await _http.get('/api/member/me/hours/');
    return parseObject(res.data, WorkHours.fromJson);
  }

  /// P5 (v2.0): feedback about Zinwe, rating 1–10. Returns the id.
  Future<int> sendFeedback({required int rating, String? message}) async {
    final res = await _http.post(
      '/api/member/feedback/',
      body: {'rating': rating, 'message': ?message},
    );
    return parseObject(res.data, readId);
  }

  /// P6: "Report a bug" / Support question. [context] carries app details
  /// only (never message text); the server adds the session's app and
  /// version. [screenshotB64] is a PNG or JPG, at most 5 MB once decoded.
  Future<int> reportIssue({
    required String description,
    String? kind,
    String? page,
    Map<String, Object?>? context,
    String? screenshotB64,
  }) async {
    final res = await _http.post(
      '/api/member/issues/',
      body: {
        'description': description,
        'kind': ?kind,
        'page': ?page,
        'context': ?context,
        'screenshot_b64': ?screenshotB64,
      },
    );
    return parseObject(res.data, readId);
  }
}

MemberPicture? _readPicture(Map<String, Object?> json) {
  final value = json['picture'];
  return value == null ? null : parseObject(value, MemberPicture.fromJson);
}
