import 'package:zinwe_api/zinwe_api.dart';

/// Which of the two apps is running. Package IDs are fixed by the owner and
/// never change (DECISIONS D8a).
enum AppKind {
  member(
    apiName: 'zinwe',
    displayName: 'Zinwe',
    packageId: 'io.zinwe.app',
    authScheme: AuthScheme.member,
  ),
  business(
    apiName: 'zinwe_business',
    displayName: 'Zinwe Business',
    packageId: 'io.zinwe.business',
    authScheme: AuthScheme.owner,
  );

  const AppKind({
    required this.apiName,
    required this.displayName,
    required this.packageId,
    required this.authScheme,
  });

  /// The app name the backend knows (`X-Zinwe-App`, push `app`).
  final String apiName;

  /// The name on the phone for the prod flavour.
  final String displayName;

  /// The prod Android application ID (dev adds `.dev`).
  final String packageId;

  /// How this app's token is sent.
  final AuthScheme authScheme;
}
