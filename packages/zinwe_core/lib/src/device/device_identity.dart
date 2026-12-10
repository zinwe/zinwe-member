import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zinwe_api/zinwe_api.dart';

import '../providers.dart';
import '../storage/key_value_store.dart';

/// What the sessions list shows for this phone (core §4.1 `ClientInfo`).
@immutable
final class DeviceDetails {
  const DeviceDetails({required this.deviceName, required this.osVersion});

  /// e.g. `Pixel 8`, `Samsung SM-S911B`.
  final String deviceName;

  /// e.g. `Android 15`.
  final String osVersion;
}

/// Reads [DeviceDetails]. Swapped in tests.
abstract interface class DeviceDetailsReader {
  Future<DeviceDetails> read();
}

/// The name people know their phone by: the model, with the maker in front
/// unless the model already says it (Google Pixels say "Pixel 8").
String androidDeviceName(String manufacturer, String model) {
  final maker = manufacturer.trim();
  final m = model.trim();
  if (m.isEmpty) return maker.isEmpty ? 'Android phone' : maker;
  if (maker.isEmpty ||
      maker.toLowerCase() == 'google' ||
      m.toLowerCase().startsWith(maker.toLowerCase())) {
    return m;
  }
  return '${maker[0].toUpperCase()}${maker.substring(1)} $m';
}

/// [DeviceDetailsReader] over device_info_plus. Never throws: a phone that
/// won't say gets a plain name.
final class PluginDeviceDetailsReader implements DeviceDetailsReader {
  const PluginDeviceDetailsReader();

  @override
  Future<DeviceDetails> read() async {
    try {
      final plugin = DeviceInfoPlugin();
      switch (defaultTargetPlatform) {
        case TargetPlatform.android:
          final info = await plugin.androidInfo;
          return DeviceDetails(
            deviceName: androidDeviceName(info.manufacturer, info.model),
            osVersion: 'Android ${info.version.release}',
          );
        case TargetPlatform.iOS:
          final info = await plugin.iosInfo;
          return DeviceDetails(
            deviceName: info.modelName.isEmpty ? info.model : info.modelName,
            osVersion: 'iOS ${info.systemVersion}',
          );
        case _:
          return const DeviceDetails(deviceName: 'Phone', osVersion: '');
      }
    } on Object {
      return const DeviceDetails(deviceName: 'Phone', osVersion: '');
    }
  }
}

/// Small non-secret values (install id, live cursor), Keystore-backed.
final keyValueStoreProvider = Provider<KeyValueStore>(
  (ref) => const SecureKeyValueStore(),
);

/// This install's UUID, one per app.
final installIdProvider = Provider<InstallId>((ref) {
  final kind = ref.watch(appEnvironmentProvider).kind;
  return InstallId(
    ref.watch(keyValueStoreProvider),
    key: 'zinwe.${kind.apiName}.install_id',
  );
});

final deviceDetailsReaderProvider = Provider<DeviceDetailsReader>(
  (ref) => const PluginDeviceDetailsReader(),
);

/// Sent with sign-in verify and select, so the sessions list can name this
/// phone (core §4.1).
final clientInfoProvider = FutureProvider<ClientInfo>((ref) async {
  final env = ref.watch(appEnvironmentProvider);
  final device = await ref.watch(deviceDetailsReaderProvider).read();
  final installId = await ref.watch(installIdProvider).get();
  return ClientInfo(
    app: env.kind.apiName,
    platform: env.platform,
    deviceName: device.deviceName,
    osVersion: device.osVersion,
    appVersion: env.appVersion,
    installId: installId,
  );
});
