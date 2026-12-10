/// The store page to open for "Update Zinwe" (core §6 `store_url`).
///
/// The value comes from the server (the 426 body or the version check), so
/// only an `https` Google Play link is opened; anything else (another host,
/// `http`, `market:`, a malformed value) falls back to [fallback], the app's
/// own Play page (review a1a #13).
Uri safeStoreUrl(String? raw, {required Uri fallback}) {
  final text = raw?.trim() ?? '';
  if (text.isEmpty) return fallback;
  final uri = Uri.tryParse(text);
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host.toLowerCase() != 'play.google.com' ||
      uri.hasPort) {
    return fallback;
  }
  return uri;
}
