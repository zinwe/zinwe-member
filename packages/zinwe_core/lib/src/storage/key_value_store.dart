import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// A small string store. The app keeps its few non-secret values (install
/// id, live cursor) in the same Keystore-backed storage as the token, so no
/// extra plugin is needed.
abstract interface class KeyValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

final class SecureKeyValueStore implements KeyValueStore {
  const SecureKeyValueStore([this._storage = const FlutterSecureStorage()]);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// In-memory [KeyValueStore] for tests.
final class MemoryKeyValueStore implements KeyValueStore {
  MemoryKeyValueStore([Map<String, String>? values]) : values = values ?? {};

  final Map<String, String> values;

  /// How many writes reached the store (tests check coalescing).
  int writes = 0;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    writes += 1;
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async => values.remove(key);
}

/// This install's id (core §5.1 `install_id`, ClientInfo): a random UUID v4
/// made once and kept until the app is removed.
final class InstallId {
  InstallId(this._store, {required this.key, Random? random})
    : _random = random ?? Random.secure();

  final KeyValueStore _store;
  final String key;
  final Random _random;
  Future<String>? _value;

  /// Used while secure storage is blocked, so this run keeps one id.
  String? _fallback;

  /// Never throws: when storage is blocked this run uses an in-memory id
  /// and the next call tries storage again.
  Future<String> get() => _value ??= _load();

  Future<String> _load() async {
    final String? saved;
    try {
      saved = await _store.read(key);
    } on Object {
      // Don't overwrite an id that may be there: try again next time.
      _value = null;
      return _fallback ??= uuidV4(_random);
    }
    if (saved != null && _uuid.hasMatch(saved)) return saved;
    final made = _fallback ?? uuidV4(_random);
    try {
      await _store.write(key, made);
    } on Object {
      _value = null;
      _fallback = made;
    }
    return made;
  }

  static final RegExp _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );
}

/// A random (version 4) UUID.
String uuidV4(Random random) {
  final b = List<int>.generate(16, (_) => random.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final hex = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

/// The live cursor between runs (core §3.8 "Client persistence"): read once
/// before the live client starts, then kept in memory. Writes are coalesced
/// (one in flight, the newest value next), because a replay can move the
/// cursor hundreds of times in a second.
final class LiveCursorStore {
  LiveCursorStore(this._store, {required this.key});

  final KeyValueStore _store;
  final String key;
  ({String subject, String cursor})? _value;
  String? _pending;
  bool _writing = false;
  Future<void>? _idle;

  ({String subject, String cursor})? get value => _value;

  Future<void> load() async {
    final raw = await _store.read(key);
    _value = _parse(raw);
  }

  void save(String subject, String cursor) {
    _value = (subject: subject, cursor: cursor);
    _pending = jsonEncode({'subject': subject, 'cursor': cursor});
    if (!_writing) _idle = _drain();
  }

  /// Done when every saved value has reached the store.
  Future<void> flush() => _idle ?? Future<void>.value();

  Future<void> clear() async {
    _value = null;
    _pending = null;
    await flush();
    await _store.delete(key);
  }

  Future<void> _drain() async {
    _writing = true;
    try {
      while (_pending != null) {
        final next = _pending!;
        _pending = null;
        try {
          await _store.write(key, next);
        } on Object {
          // Storage blocked: the in-memory cursor still works for this run.
        }
      }
    } finally {
      _writing = false;
    }
  }

  static ({String subject, String cursor})? _parse(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final v = jsonDecode(raw);
      if (v is Map && v['subject'] is String && v['cursor'] is String) {
        return (subject: v['subject'] as String, cursor: v['cursor'] as String);
      }
    } on FormatException {
      // a broken value: start fresh
    }
    return null;
  }
}
