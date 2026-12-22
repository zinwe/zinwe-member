import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';

import '../storage/key_value_store.dart';
import 'store_keeper.dart';

/// A [StoreKeeper] whose databases live in memory and that has no folder,
/// for widget and provider tests of either app.
StoreKeeper memoryStoreKeeper(
  KeyValueStore secure, {
  String recordKey = 'zinwe.zinwe.store',
}) {
  // Each test container opens its own database on purpose.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  return StoreKeeper(
    secure: secure,
    recordKey: recordKey,
    directory: () async =>
        Directory('${Directory.systemTemp.path}/zinwe_test_no_store'),
    opener: (_, _) => NativeDatabase.memory(),
  );
}
