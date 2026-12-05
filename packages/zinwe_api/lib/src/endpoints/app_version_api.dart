import '../client/app_identity.dart';
import '../client/zinwe_http.dart';
import '../models/app_version_info.dart';
import '../models/parse.dart';

/// Minimum app version check (core §6). Never gated, no token needed.
final class AppVersionApi {
  const AppVersionApi(this._http);

  final ZinweHttp _http;

  Future<AppVersionInfo> check(AppIdentity identity) async {
    final res = await _http.get(
      '/api/app/version/',
      query: {
        'app': identity.app,
        'platform': identity.platform,
        'version': identity.version,
      },
      authenticate: false,
    );
    return parseObject(res.data, AppVersionInfo.fromJson);
  }
}
