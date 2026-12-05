/// Which Zinwe client is calling, sent on every request as `X-Zinwe-App`
/// (contracts/core.md §6), e.g. `zinwe/1.7.0 (android; 42)`.
final class AppIdentity {
  const AppIdentity({
    required this.app,
    required this.version,
    required this.build,
    required this.platform,
  });

  /// The app name the backend knows: `zinwe` or `zinwe_business`.
  final String app;

  /// The version name, e.g. `1.7.0`.
  final String version;

  /// The build number (Android version code), e.g. `42`.
  final String build;

  /// `android` for both phone apps.
  final String platform;

  /// The `X-Zinwe-App` header value.
  String get headerValue => '$app/$version ($platform; $build)';

  @override
  String toString() => headerValue;
}

/// How the `Authorization` header names the token.
enum AuthScheme {
  /// Member sign-in token (`zm_…`), Zinwe app (core §4.2).
  member('Member'),

  /// Owner DRF token, Zinwe Business app (core §4.2, "Owner sessions").
  owner('Token');

  const AuthScheme(this.headerPrefix);

  /// The word before the token in `Authorization: <prefix> <token>`.
  final String headerPrefix;
}
