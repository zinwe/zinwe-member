/// Build flavour, from `flutter build/run --flavor <name>`.
enum Flavor {
  /// "Zinwe Dev": dev backend, installs beside the real app.
  dev(
    defaultApiBaseUrl: 'https://dev.backend.zinwe.io',
    webBaseUrl: 'https://dev.frontend.zinwe.io',
  ),

  /// The real app on the prod backend.
  prod(
    defaultApiBaseUrl: 'https://prod.backend.zinwe.io',
    webBaseUrl: 'https://zinwe.io',
  );

  const Flavor({required this.defaultApiBaseUrl, required this.webBaseUrl});

  /// API host from docs/00-overview.md.
  final String defaultApiBaseUrl;

  /// The website, for pages the app links to (the member notice).
  final String webBaseUrl;

  /// Reads Flutter's `appFlavor`. Anything but `prod` (including none, as in
  /// tests) is dev, so a mistake never points at real customer data.
  static Flavor fromName(String? name) => name == 'prod' ? prod : dev;
}
