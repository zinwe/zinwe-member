import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:url_launcher/url_launcher.dart';

/// Play Store page of the Zinwe Business app ("See both" on sign-in).
final Uri businessAppStoreUrl = Uri.parse(
  'https://play.google.com/store/apps/details?id=io.zinwe.business',
);

/// Play Store page of this app, when the server names no store URL.
final Uri memberAppStoreUrl = Uri.parse(
  'https://play.google.com/store/apps/details?id=io.zinwe.app',
);

/// Opens a web page or a store page outside the app. Swapped in tests.
abstract interface class LinkOpener {
  /// False when nothing on the phone can open it.
  Future<bool> open(Uri url);
}

final class UrlLauncherOpener implements LinkOpener {
  const UrlLauncherOpener();

  @override
  Future<bool> open(Uri url) async {
    try {
      return await launchUrl(url, mode: LaunchMode.externalApplication);
    } on PlatformException {
      return false;
    }
  }
}

final linkOpenerProvider = Provider<LinkOpener>(
  (ref) => const UrlLauncherOpener(),
);

/// How "Update Zinwe" ended.
enum UpdateOutcome {
  /// Google Play is updating the app in place.
  started,

  /// The store page opened instead (a dev or side-loaded build, or Play said
  /// no update was ready yet).
  openedStore,

  /// Neither worked.
  failed,
}

/// MB7: Play's in-app update when the app came from Play, else the store
/// page. Swapped in tests.
abstract interface class AppUpdater {
  Future<UpdateOutcome> update({Uri? storeUrl});
}

final class PlayAppUpdater implements AppUpdater {
  const PlayAppUpdater(this._links);

  final LinkOpener _links;

  @override
  Future<UpdateOutcome> update({Uri? storeUrl}) async {
    try {
      final info = await InAppUpdate.checkForUpdate();
      if (info.updateAvailability == UpdateAvailability.updateAvailable &&
          info.immediateUpdateAllowed) {
        final result = await InAppUpdate.performImmediateUpdate();
        if (result == AppUpdateResult.success) return UpdateOutcome.started;
      }
    } on PlatformException {
      // Not installed from Play (dev builds): use the store page.
    } on MissingPluginException {
      // Not on Android.
    }
    final opened = await _links.open(storeUrl ?? memberAppStoreUrl);
    return opened ? UpdateOutcome.openedStore : UpdateOutcome.failed;
  }
}

final appUpdaterProvider = Provider<AppUpdater>(
  (ref) => PlayAppUpdater(ref.watch(linkOpenerProvider)),
);
