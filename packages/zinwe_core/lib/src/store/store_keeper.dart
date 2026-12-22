import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift/isolate.dart' show DriftRemoteException;
import 'package:drift/native.dart';
import 'package:sqlite3/sqlite3.dart' show Database, SqliteException;

import '../storage/key_value_store.dart';
import 'schema.dart';

/// Opens the database file with its key. Tests pass an in-memory opener.
typedef StoreOpener = QueryExecutor Function(File file, String keyHex);

/// What [StoreKeeper.open] gave back.
final class OpenedStore {
  const OpenedStore(this.db, {required this.persistent});

  final ZinweDatabase db;

  /// False when the encrypted file could not be used: the store then lives
  /// in memory for this run only (never a plain file on disk).
  final bool persistent;
}

/// Keeps the one encrypted database of the signed-in session (specs/v20.md
/// §6.1): its file name and its 256-bit key live in secure storage (the
/// Android Keystore), never in the database folder and never in a backup.
///
/// * [open] reuses the session's file, or makes a new file and key.
/// * [wipe] closes the database, deletes the file (and its `-wal`, `-shm`,
///   `-journal`) and forgets the key. It runs on sign-out, on every 401 with a
///   session code, on `session.revoked` / `member.closed` / `company.closed`
///   (they end in a 401 at the next ticket) and before a new sign-in, so a
///   second account on the phone never sees the first one's data.
/// * Any other `zinwe_store_*.db` in the folder is an orphan (an app killed
///   mid-wipe) and is deleted by both.
final class StoreKeeper {
  StoreKeeper({
    required this._secure,
    required this.recordKey,
    required this._directory,
    StoreOpener? opener,
    Random? random,
  }) : _opener = opener ?? openEncrypted,
       _random = random ?? Random.secure();

  final KeyValueStore _secure;

  /// Secure-storage key of the record, one per app (`zinwe.zinwe.store`).
  final String recordKey;
  final Future<Directory> Function() _directory;
  final StoreOpener _opener;
  final Random _random;

  static const String filePrefix = 'zinwe_store_';
  static const String fileSuffix = '.db';

  ZinweDatabase? _open;

  /// Opens (or makes) this session's database. A file that no longer opens
  /// with its key (a broken file, a lost key) is a cache: it is deleted and
  /// a fresh one made. If even a fresh encrypted file fails (no SQLCipher in
  /// this build), the store runs in memory and nothing is written to disk.
  ///
  /// A failure that says nothing about the file (the Keystore did not
  /// answer, disk full, an I/O error, a locked file) deletes nothing: the
  /// store runs in memory for this run and the next start tries the file
  /// again, so unsent outbox ops survive (a1b #8, #19).
  Future<OpenedStore> open() async {
    final dir = await _directory();
    final read = await _readRecord();
    if (read.failed) return _inMemory();
    var record = read.record;
    if (record != null) {
      final file = File(_path(dir, record.file));
      try {
        final db = await _tryOpen(file, record.key);
        await _sweep(dir, keep: record.file);
        return OpenedStore(_open = db, persistent: true);
      } on Object catch (e) {
        if (!fileIsBad(e)) return _inMemory();
      }
      await _deleteFiles(dir, record.file);
    }
    record = _StoreRecord(
      file: '$filePrefix${_hex(8)}$fileSuffix',
      key: _hex(32),
    );
    await _writeRecord(record);
    await _sweep(dir, keep: record.file);
    try {
      final db = await _tryOpen(File(_path(dir, record.file)), record.key);
      return OpenedStore(_open = db, persistent: true);
    } on Object {
      // A fresh file holds nothing yet: drop it whatever went wrong.
    }
    await _deleteFiles(dir, record.file);
    await _deleteRecord();
    return _inMemory();
  }

  OpenedStore _inMemory() => OpenedStore(
    _open = ZinweDatabase(NativeDatabase.memory()),
    persistent: false,
  );

  /// True when [error] from opening a file means the file itself cannot be
  /// read with its key: the cipher check failed (wrong key, no SQLCipher)
  /// or SQLite says it is not a database / corrupt. Anything else (I/O,
  /// full disk, busy, an isolate that did not start) is passing.
  static bool fileIsBad(Object error) {
    var cause = error;
    for (var i = 0; i < 4 && cause is DriftRemoteException; i++) {
      cause = cause.remoteCause;
    }
    if (cause is StateError) return true; // encryptSetup's cipher check
    if (cause is SqliteException) {
      final code = cause.resultCode;
      return code == _sqliteNotADb || code == _sqliteCorrupt;
    }
    return false;
  }

  static const int _sqliteCorrupt = 11;
  static const int _sqliteNotADb = 26;

  /// Closes and deletes the session's database and its key. Never throws:
  /// a file that cannot be deleted now is an orphan the next [open] or
  /// [wipe] removes.
  Future<void> wipe() async {
    final db = _open;
    _open = null;
    if (db != null) {
      try {
        await db.close();
      } on Object {
        // Already closed.
      }
    }
    final record = (await _readRecord()).record;
    await _deleteRecord();
    try {
      final dir = await _directory();
      if (record != null) await _deleteFiles(dir, record.file);
      await _sweep(dir);
    } on Object {
      // No folder yet, or it is busy: the next open sweeps.
    }
  }

  /// Opens [file]; throws what the open threw.
  Future<ZinweDatabase> _tryOpen(File file, String key) async {
    final db = ZinweDatabase(_opener(file, key));
    try {
      // Forces the open: the key, the SQLCipher check and the schema.
      await db.customSelect('SELECT count(*) AS n FROM sqlite_master').get();
      return db;
    } on Object {
      try {
        await db.close();
      } on Object {
        // Never opened.
      }
      rethrow;
    }
  }

  /// The record, none (`record` null), or `failed` when secure storage
  /// could not be read: then nobody knows which file is the session's.
  Future<({_StoreRecord? record, bool failed})> _readRecord() async {
    final String? raw;
    try {
      raw = await _secure.read(recordKey);
    } on Object {
      return (record: null, failed: true);
    }
    return (record: _parseRecord(raw), failed: false);
  }

  static _StoreRecord? _parseRecord(String? raw) {
    if (raw == null) return null;
    try {
      final v = jsonDecode(raw);
      if (v is Map &&
          v['file'] is String &&
          v['key'] is String &&
          _fileName.hasMatch(v['file'] as String) &&
          _keyHex.hasMatch(v['key'] as String)) {
        return _StoreRecord(file: v['file'] as String, key: v['key'] as String);
      }
    } on FormatException {
      // Broken record: make a new store.
    }
    return null;
  }

  Future<void> _writeRecord(_StoreRecord record) =>
      _secure.write(recordKey, jsonEncode(record.toJson()));

  Future<void> _deleteRecord() async {
    try {
      await _secure.delete(recordKey);
    } on Object {
      // Storage blocked: the record no longer matches any file.
    }
  }

  Future<void> _sweep(Directory dir, {String? keep}) async {
    if (!dir.existsSync()) return;
    for (final entity in dir.listSync()) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      if (!name.startsWith(filePrefix)) continue;
      final base = _baseName(name);
      if (base == null || base == keep) continue;
      await _deleteFile(entity);
    }
  }

  Future<void> _deleteFiles(Directory dir, String name) async {
    for (final suffix in const ['', '-wal', '-shm', '-journal']) {
      await _deleteFile(File(_path(dir, '$name$suffix')));
    }
  }

  static Future<void> _deleteFile(File file) async {
    try {
      if (file.existsSync()) await file.delete();
    } on FileSystemException {
      // Busy: an orphan for the next sweep.
    }
  }

  /// `zinwe_store_ab12.db-wal` → `zinwe_store_ab12.db`.
  static String? _baseName(String name) {
    final end = name.indexOf(fileSuffix);
    if (end < 0) return null;
    return name.substring(0, end + fileSuffix.length);
  }

  static String _path(Directory dir, String name) =>
      '${dir.path}${Platform.pathSeparator}$name';

  String _hex(int bytes) => [
    for (var i = 0; i < bytes; i++)
      _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();

  static final RegExp _fileName = RegExp(r'^zinwe_store_[0-9a-f]{16}\.db$');
  static final RegExp _keyHex = RegExp(r'^[0-9a-f]{64}$');
}

final class _StoreRecord {
  const _StoreRecord({required this.file, required this.key});

  final String file;
  final String key;

  Map<String, Object?> toJson() => {'file': file, 'key': key};
}

/// Opens [file] encrypted, on a background isolate.
///
/// The native library is SQLite3 Multiple Ciphers (pubspec `hooks:
/// user_defines: sqlite3: source: sqlite3mc`), used in its SQLCipher scheme
/// (AES-256-CBC with HMAC-SHA512 per page, SQLCipher 4 file format). The
/// 256-bit key goes in raw as `x'…'`. A build whose SQLite has no cipher
/// (package:sqlite3 can silently fall back to the system's SQLite if its
/// native asset fails to load) fails the open instead of writing a plain
/// file.
QueryExecutor openEncrypted(File file, String keyHex) {
  if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(keyHex)) {
    throw ArgumentError.value('(hidden)', 'keyHex', 'not a 256-bit hex key');
  }
  return NativeDatabase.createInBackground(file, setup: encryptSetup(keyHex));
}

/// The open steps for [openEncrypted]: cipher check, scheme, key.
void Function(Database db) encryptSetup(String keyHex) => (db) {
  db
    ..execute("PRAGMA cipher = 'sqlcipher'")
    ..execute("PRAGMA key = \"x'$keyHex'\"");
  // After the key: on a plain SQLite both pragmas were ignored and the
  // function is missing; on a wrong key the file does not read.
  if (!hasCipher(db)) {
    throw StateError('No cipher, or the key does not open this file.');
  }
  db.execute('PRAGMA journal_mode = WAL');
};

/// True when this SQLite is SQLite3 Multiple Ciphers and the open file
/// reads with the key given.
bool hasCipher(Database db) {
  try {
    final rows = db.select(
      'SELECT sqlite3mc_version() AS v, '
      '(SELECT count(*) FROM sqlite_master) AS n',
    );
    return rows.isNotEmpty && '${rows.first['v'] ?? ''}'.isNotEmpty;
  } on Object {
    return false;
  }
}
