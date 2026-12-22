import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_core/zinwe_core.dart';

void main() {
  late Directory dir;
  late MemoryKeyValueStore secure;

  var seed = 0;
  StoreKeeper keeper({StoreOpener? opener}) => StoreKeeper(
    secure: secure,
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
}
