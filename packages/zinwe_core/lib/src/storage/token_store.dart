import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Where the sign-in token lives. Only the session code reads or writes it;
/// never log it or put it in widget state.
abstract interface class TokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

/// [TokenStore] over the Android Keystore (flutter_secure_storage).
///
/// Keeps the value in memory after the first read, because the API client
/// asks for it on every request.
final class SecureTokenStore implements TokenStore {
  SecureTokenStore({
    required this.key,
    this._storage = const FlutterSecureStorage(),
  });

  /// Storage key, one per app, e.g. `zinwe.zinwe.token`.
  final String key;
  final FlutterSecureStorage _storage;
  String? _cached;
  bool _loaded = false;

  @override
  Future<String?> read() async {
    if (!_loaded) {
      _cached = await _storage.read(key: key);
      _loaded = true;
    }
    return _cached;
  }

  @override
  Future<void> write(String token) async {
    await _storage.write(key: key, value: token);
    _cached = token;
    _loaded = true;
  }

  @override
  Future<void> clear() async {
    _cached = null;
    _loaded = true;
    await _storage.delete(key: key);
  }
}

/// In-memory [TokenStore] for tests and previews.
final class MemoryTokenStore implements TokenStore {
  MemoryTokenStore([this._token]);

  String? _token;

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> write(String token) async => _token = token;

  @override
  Future<void> clear() async => _token = null;
}
