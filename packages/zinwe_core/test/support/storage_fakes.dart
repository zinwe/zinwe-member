import 'package:zinwe_core/zinwe_core.dart';

/// A [KeyValueStore] whose reads or writes can be made to throw, like a
/// Keystore that is locked or broken.
final class FlakyKeyValueStore implements KeyValueStore {
  final Map<String, String> values = {};
  bool failReads = false;
  bool failWrites = false;
  int reads = 0;

  @override
  Future<String?> read(String key) async {
    reads += 1;
    if (failReads) throw StateError('keystore blocked');
    return values[key];
  }

  @override
  Future<void> write(String key, String value) async {
    if (failWrites) throw StateError('keystore blocked');
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async => values.remove(key);
}

/// A [TokenStore] that can't save (reads say signed out).
final class FailingTokenStore implements TokenStore {
  @override
  Future<String?> read() async => null;

  @override
  Future<void> write(String token) async =>
      throw StateError('keystore blocked');

  @override
  Future<void> clear() async {}
}

/// Device details that throw until [fail] is cleared.
final class FlakyDeviceReader implements DeviceDetailsReader {
  bool fail = false;

  @override
  Future<DeviceDetails> read() async {
    if (fail) throw StateError('no device info');
    return const DeviceDetails(deviceName: 'Pixel 8', osVersion: 'Android 15');
  }
}
