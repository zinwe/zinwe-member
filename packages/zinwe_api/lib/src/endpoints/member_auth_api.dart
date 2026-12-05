import '../client/zinwe_http.dart';
import '../models/client_info.dart';
import '../models/consent.dart';
import '../models/parse.dart';
import '../models/sign_in_steps.dart';
import '../models/signed_in.dart';

/// Member sign-in: email + one-time code (contracts/core.md §4.1, §4.5).
///
/// Steps 1, 2 and 2b go without a token. On [SignedIn], store the token at
/// once (secure storage) before anything else.
final class MemberAuthApi {
  const MemberAuthApi(this._http);

  final ZinweHttp _http;

  /// Step 1. Same answer whether or not the email is a member's.
  /// Throws `ThrottledError` (429) with `retryAfter`.
  Future<CodeRequested> requestCode(String email) async {
    final res = await _http.post(
      '/api/member/auth/code/',
      body: {'email': email},
      authenticate: false,
    );
    return parseObject(res.data, CodeRequested.fromJson);
  }

  /// Step 2. Errors: 400 `invalid_code`, 403 `app_access_off` /
  /// `member_inactive` / `plan_no_app`, 429.
  Future<VerifyResult> verify({
    required String email,
    required String code,
    required ClientInfo client,
  }) async {
    final res = await _http.post(
      '/api/member/auth/verify/',
      body: {'email': email, 'code': code, 'client': client.toJson()},
      authenticate: false,
    );
    return parseObject(res.data, VerifyResult.fromJson);
  }

  /// Step 2b, when [verify] answered with several companies.
  /// Error: 400 `pick_expired`.
  Future<SignedIn> select({
    required String pickToken,
    required int memberId,
    required ClientInfo client,
  }) async {
    final res = await _http.post(
      '/api/member/auth/select/',
      body: {
        'pick_token': pickToken,
        'member_id': memberId,
        'client': client.toJson(),
      },
      authenticate: false,
    );
    return parseObject(res.data, SignedIn.fromJson);
  }

  /// Step 3, only when `consent.needsAcceptance`. [version] must be the
  /// current version from [Consent.currentVersion].
  Future<Consent> acceptConsent(String version) async {
    final res = await _http.post(
      '/api/member/consent/',
      body: {'version': version},
    );
    return parseObject(
      res.data,
      (json) => parseObject(json['consent'], Consent.fromJson),
    );
  }

  /// Signs out this phone (204). Never gated by version or consent.
  Future<void> logout() => _http.post('/api/member/auth/logout/');
}
