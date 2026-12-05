import '../client/api_error.dart';
import '../client/zinwe_http.dart';
import '../models/member_me.dart';
import '../models/member_session.dart';
import '../models/parse.dart';

/// The signed-in member's own account and sessions (core §4.3).
final class MemberSessionsApi {
  const MemberSessionsApi(this._http);

  final ZinweHttp _http;

  /// `GET /api/member/me/`; open even while consent is pending.
  Future<MemberMe> me() async {
    final res = await _http.get('/api/member/me/');
    return parseObject(res.data, MemberMe.fromJson);
  }

  /// Signed-in phones and browsers, the current one marked.
  Future<List<MemberSession>> list() async {
    final res = await _http.get('/api/member/sessions/');
    return parseList(res.data, MemberSession.fromJson);
  }

  /// Signs out one session by its id.
  Future<void> revoke(String sessionId) =>
      _http.delete('/api/member/sessions/${Uri.encodeComponent(sessionId)}/');

  /// "Sign out everywhere". Returns how many sessions were signed out.
  Future<int> signOutAll({bool keepCurrent = false}) async {
    final res = await _http.post(
      '/api/member/sessions/sign-out-all/',
      body: {'keep_current': keepCurrent},
    );
    return parseObject(res.data, (json) {
      final count = json['signed_out'];
      if (count is! int) throw const ResponseFormatError('No signed_out count');
      return count;
    });
  }
}
