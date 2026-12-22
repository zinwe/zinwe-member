import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_core/zinwe_core.dart';

import '../support/storage_fakes.dart';

void main() {
  late Directory dir;
  late MemoryKeyValueStore secure;

  var seed = 0;
  StoreKeeper keeper({StoreOpener? opener, KeyValueStore? on}) => StoreKeeper(
    secure: on ?? secure,
    recordKey: 'zinwe.zinwe.store',
    directory: () async => dir,
    opener: opener,
    random: Random(seed++),
  );

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  setUp(() {
    dir = Directory.systemTemp.createTempSync('zinwe_store_test_');
    secure = MemoryKeyValueStore();
  });

  tearDown(() {
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows may hold the file a moment longer.
    }
  });

  List<String> dbFiles() => [
    for (final f in dir.listSync().whereType<File>()) f.uri.pathSegments.last,
  ]..sort();

  test('the file is encrypted (SQLCipher scheme) and its key lives in secure '
      'storage only', () async {
    final k = keeper();
    final opened = await k.open();
    expect(opened.persistent, isTrue);
    final scheme = await opened.db
        .customSelect("SELECT sqlite3mc_config('cipher') AS c")
        .getSingle();
    expect(scheme.data['c'], 'sqlcipher');
    await opened.db
        .into(opened.db.kv)
        .insert(
          KvCompanion.insert(key: 'live_cursor', value: 'secret-ish 10239'),
        );
    await opened.db.close();

    final record = secure.values['zinwe.zinwe.store']!;
    expect(record, contains('"key"'));
    final files = dbFiles().where((n) => n.endsWith('.db')).toList();
    expect(files, hasLength(1));
    final bytes = File('${dir.path}/${files.single}').readAsBytesSync();
    expect(String.fromCharCodes(bytes.take(15)), isNot('SQLite format 3'));
    expect(String.fromCharCodes(bytes), isNot(contains('secret-ish')));

    // Same record, same file: the data is still there.
    final again = await keeper().open();
    final row = await again.db.select(again.db.kv).getSingle();
    expect(row.value, 'secret-ish 10239');
    await again.db.close();
  });

  test(
    'a wrong key never opens the file: it is replaced by a fresh one',
    () async {
      final first = await keeper().open();
      await first.db
          .into(first.db.kv)
          .insert(KvCompanion.insert(key: 'a', value: 'b'));
      await first.db.close();
      final oldFile = dbFiles().firstWhere((n) => n.endsWith('.db'));
      secure.values['zinwe.zinwe.store'] = secure.values['zinwe.zinwe.store']!
          .replaceFirst(RegExp(r'"key":"[0-9a-f]{4}'), '"key":"0000');

      final second = await keeper().open();
      expect(second.persistent, isTrue);
      expect(await second.db.select(second.db.kv).get(), isEmpty);
      await second.db.close();
      expect(dbFiles(), isNot(contains(oldFile)));
    },
  );

  test('wipe deletes the file, its journal files and the key', () async {
    final k = keeper();
    final opened = await k.open();
    await opened.db
        .into(opened.db.kv)
        .insert(KvCompanion.insert(key: 'a', value: 'b'));
    File('${dir.path}/zinwe_store_00000000000000aa.db').writeAsStringSync('x');
    File('${dir.path}/unrelated.txt').writeAsStringSync('keep');
    await k.wipe();
    expect(dbFiles(), ['unrelated.txt']);
    expect(secure.values.containsKey('zinwe.zinwe.store'), isFalse);
  });

  test('a build without SQLCipher keeps the store in memory, never a plain '
      'file', () async {
    final k = keeper(
      opener: (file, key) =>
          NativeDatabase(file, setup: (db) => throw StateError('no SQLCipher')),
    );
    final opened = await k.open();
    expect(opened.persistent, isFalse);
    await opened.db
        .into(opened.db.kv)
        .insert(KvCompanion.insert(key: 'a', value: 'b'));
    expect(await opened.db.select(opened.db.kv).get(), hasLength(1));
    await opened.db.close();
    expect(dbFiles(), isEmpty);
    expect(secure.values.containsKey('zinwe.zinwe.store'), isFalse);
  });

  test(
    'a1b #22: while the database is open its WAL holds no plaintext',
    () async {
      final k = keeper();
      final opened = await k.open();
      const marker = 'plain-marker-5521 Reached the site';
      for (var i = 0; i < 20; i++) {
        await opened.db
            .into(opened.db.kv)
            .insert(KvCompanion.insert(key: 'k$i', value: '$marker $i'));
      }
      final wal = dir.listSync().whereType<File>().firstWhere(
        (f) => f.path.endsWith('.db-wal'),
      );
      final bytes = wal.readAsBytesSync();
      expect(
        bytes,
        isNotEmpty,
        reason: 'the rows sit in the WAL until a checkpoint',
      );
      final text = String.fromCharCodes(bytes);
      expect(text, isNot(contains('plain-marker-5521')));
      expect(text, isNot(contains('SQLite format 3')));
      expect(text, isNot(contains('CREATE TABLE')));
      await opened.db.close();
    },
  );

  test('a1b #8: secure storage that fails to answer deletes nothing: this '
      'run is in memory, the next one finds the data', () async {
    final flaky = FlakyKeyValueStore();
    final first = await keeper(on: flaky).open();
    await first.db
        .into(first.db.kv)
        .insert(KvCompanion.insert(key: 'outbox', value: 'kept'));
    await first.db.close();
    final files = dbFiles();
    final record = flaky.values['zinwe.zinwe.store'];

    flaky.failReads = true;
    final hiccup = await keeper(on: flaky).open();
    expect(hiccup.persistent, isFalse);
    expect(await hiccup.db.select(hiccup.db.kv).get(), isEmpty);
    await hiccup.db.close();
    expect(dbFiles(), files);
    expect(flaky.values['zinwe.zinwe.store'], record);

    flaky.failReads = false;
    final again = await keeper(on: flaky).open();
    expect(again.persistent, isTrue);
    expect((await again.db.select(again.db.kv).getSingle()).value, 'kept');
    await again.db.close();
  });

  test('a1b #19: a passing open failure (I/O, busy) keeps the file and its '
      'key; only a bad file or key is replaced', () async {
    final first = await keeper().open();
    await first.db
        .into(first.db.kv)
        .insert(KvCompanion.insert(key: 'outbox', value: 'kept'));
    await first.db.close();
    final files = dbFiles();
    final record = secure.values['zinwe.zinwe.store'];

    for (final error in <Exception>[
      const FileSystemException('No space left on device'),
      SqliteException(extendedResultCode: 10, message: 'disk I/O error'),
      SqliteException(extendedResultCode: 5, message: 'database is locked'),
    ]) {
      final opened = await keeper(
        opener: (file, key) => NativeDatabase(file, setup: (db) => throw error),
      ).open();
      expect(opened.persistent, isFalse, reason: '$error');
      await opened.db.close();
      expect(dbFiles(), files);
      expect(secure.values['zinwe.zinwe.store'], record);
    }

    final again = await keeper().open();
    expect((await again.db.select(again.db.kv).getSingle()).value, 'kept');
    await again.db.close();

    expect(StoreKeeper.fileIsBad(StateError('No cipher')), isTrue);
    expect(
      StoreKeeper.fileIsBad(
        SqliteException(extendedResultCode: 26, message: 'not a database'),
      ),
      isTrue,
    );
    expect(StoreKeeper.fileIsBad(const FileSystemException('busy')), isFalse);
  });
}
