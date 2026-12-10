import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show appFlavor;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:zinwe_api/zinwe_api.dart';

import 'app_kind.dart';
import 'flavor.dart';

/// `--dart-define=ZINWE_API_BASE_URL=http://10.0.2.2:8000` points a dev build
/// at a local backend (10.0.2.2 is the host PC from an emulator).
const String _apiBaseUrlDefine = String.fromEnvironment('ZINWE_API_BASE_URL');

/// Everything that differs between apps, flavours and builds. Made once in
/// `main()` and given to the app through `appEnvironmentProvider`.
@immutable
final class AppEnvironment {
  const AppEnvironment({
    required this.kind,
    required this.flavor,
    required this.apiBaseUrl,
    required this.appVersion,
    required this.buildNumber,
    this.platform = 'android',
  });

  /// Builds the environment from raw inputs. [apiBaseUrlOverride] (from
  /// `--dart-define=ZINWE_API_BASE_URL=…`, e.g. a local backend) is honoured
  /// in the dev flavour only; prod always talks to the prod API.
  factory AppEnvironment.resolve({
    required AppKind kind,
    required String? flavorName,
    required String appVersion,
    required String buildNumber,
    String? apiBaseUrlOverride,
    String platform = 'android',
  }) {
    final flavor = Flavor.fromName(flavorName);
    final override = apiBaseUrlOverride ?? '';
    final useOverride = flavor == Flavor.dev && override.isNotEmpty;
    return AppEnvironment(
      kind: kind,
      flavor: flavor,
      apiBaseUrl: Uri.parse(useOverride ? override : flavor.defaultApiBaseUrl),
      appVersion: appVersion,
      buildNumber: buildNumber,
      platform: platform,
    );
  }

  /// Reads the flavour, version and build of the running app.
  static Future<AppEnvironment> load(AppKind kind) async {
    final info = await PackageInfo.fromPlatform();
    return AppEnvironment.resolve(
      kind: kind,
      flavorName: appFlavor,
      appVersion: info.version,
      buildNumber: info.buildNumber,
      apiBaseUrlOverride: _apiBaseUrlDefine,
      platform: switch (defaultTargetPlatform) {
        TargetPlatform.android => 'android',
        TargetPlatform.iOS => 'ios',
        final other => other.name.toLowerCase(),
      },
    );
  }

  final AppKind kind;
  final Flavor flavor;
  final Uri apiBaseUrl;
  final String appVersion;
  final String buildNumber;
  final String platform;

  bool get isDev => flavor == Flavor.dev;

  /// A page on the website, e.g. the member notice `/legal/member-notice`.
  ///
  /// [path] may come from the server (`notice_url`), so only a relative path
  /// or an `https` URL on the website's own host is used; anything else
  /// (another host, `http`, `intent:`, a broken value) opens [fallback] on
  /// the website instead (review a1a #13).
  Uri webPage(String path, {String fallback = '/'}) {
    final base = Uri.parse(flavor.webBaseUrl);
    final parsed = Uri.tryParse(path.trim());
    if (parsed != null && path.trim().isNotEmpty) {
      final page = base.resolveUri(parsed);
      if (page.scheme == 'https' &&
          page.host.toLowerCase() == base.host.toLowerCase() &&
          !page.hasPort) {
        return page;
      }
    }
    return base.resolve(fallback);
  }

  /// The name shown in the app, e.g. "Zinwe Dev".
  String get displayName =>
      isDev ? '${kind.displayName} Dev' : kind.displayName;

  /// What the API client sends as `X-Zinwe-App`.
  AppIdentity get identity => AppIdentity(
    app: kind.apiName,
    version: appVersion,
    build: buildNumber,
    platform: platform,
  );
}
