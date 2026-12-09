import '../client/zinwe_http.dart';
import '../models/parse.dart';
import '../models/push.dart';

/// Phone push registration and settings (core §5.1, member-api X1–X2).
/// Both apps: `Member` token for Zinwe, owner `Token` for Zinwe Business.
///
/// The FCM token is a credential for this phone: never log it.
final class PushApi {
  const PushApi(this._http);

  final ZinweHttp _http;

  static const String _device = '/api/push/device/';
  static const String _settings = '/api/push/settings/';

  /// X1 `PUT`: registers (or moves) this install's FCM token. [app] is
  /// `zinwe` or `zinwe_business` and must match the token kind.
  Future<PushRegistration> register({
    required String app,
    required String installId,
    required String fcmToken,
    required String appVersion,
    String? locale,
  }) async {
    final res = await _http.put(
      _device,
      body: {
        'app': app,
        'install_id': installId,
        'fcm_token': fcmToken,
        'app_version': appVersion,
        'locale': ?locale,
      },
    );
    return parseObject(res.data, PushRegistration.fromJson);
  }

  /// X1 `DELETE`: on sign-out. Never gated by version or consent.
  Future<void> unregister({required String app, required String installId}) =>
      _http.delete(_device, body: {'app': app, 'install_id': installId});

  /// X2 `GET`.
  Future<PushSettings> settings() async {
    final res = await _http.get(_settings);
    return parseObject(res.data, PushSettings.fromJson);
  }

  /// X2 `PATCH`: sends only the parts given.
  Future<PushSettings> updateSettings({
    Map<String, bool>? kinds,
    QuietHours? quiet,
    bool? preview,
  }) async {
    final res = await _http.patch(
      _settings,
      body: {'kinds': ?kinds, 'quiet': ?quiet?.toJson(), 'preview': ?preview},
    );
    return parseObject(res.data, PushSettings.fromJson);
  }
}
