import '../client/zinwe_http.dart';

/// Owner calls used by the Zinwe Business app (owner `Token` auth).
///
/// TODO(A1): owner sign-in (`POST /api/auth/login/`, `/api/auth/login/otp/*`,
/// docs/15-api-reference.md) with its `AuthResponse` model, after reading the
/// backend serializer; not shaped here to avoid guessing fields.
final class OwnerAuthApi {
  const OwnerAuthApi(this._http);

  final ZinweHttp _http;

  /// Deletes this owner token on the server (`POST /api/auth/logout/`).
  /// Note: the owner shares one token across browsers (core §4.2), so this
  /// also signs out the owner's web dashboard.
  Future<void> logout() => _http.post('/api/auth/logout/');
}
