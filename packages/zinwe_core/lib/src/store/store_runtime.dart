import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/isolate.dart' show DriftRemoteException;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderException;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart' show SqliteException;
import 'package:zinwe_api/zinwe_api.dart';

import '../device/device_identity.dart';
import '../env/app_kind.dart';
import '../live/live_client.dart';
import '../live/live_runtime.dart';
import '../live/machine.dart';
import '../live/types.dart';
import '../providers.dart';
import '../session/session_controller.dart';
import '../session/session_state.dart';
import '../session/version_gate.dart';
import 'chat_source.dart';
import 'local_store.dart';
import 'outbox.dart';
import 'store_keeper.dart';
import 'sync_engine.dart';

/// The folder the encrypted store lives in: the app's private support
/// folder (never external storage, never backed up: the manifest turns
/// backups off). Tests point it at a temp folder.
final storeDirectoryProvider = Provider<Future<Directory> Function()>(
  (ref) => getApplicationSupportDirectory,
);

/// The one [StoreKeeper] of the app; its record (file name + key) is kept in
/// the Keystore-backed store under `zinwe.<app>.store`.
final storeKeeperProvider = Provider<StoreKeeper>((ref) {
  final kind = ref.watch(appEnvironmentProvider).kind;
  return StoreKeeper(
    secure: ref.watch(keyValueStoreProvider),
    recordKey: 'zinwe.${kind.apiName}.store',
    directory: ref.watch(storeDirectoryProvider),
  );
});

/// The chat routes the store syncs: the member app's own, or none yet in
/// Zinwe Business (its owner adapter comes with MB26).
final chatSourceProvider = Provider<ChatSource>(
  (ref) => switch (ref.watch(appEnvironmentProvider).kind) {
    AppKind.member => MemberChatSource(ref.watch(memberChatApiProvider)),
    AppKind.business => const NoChatSource(),
  },
);

/// Where the cursor was kept before the store (MB4, secure storage); moved
/// into drift once and then deleted.
String legacyCursorKey(AppKind kind) => 'zinwe.${kind.apiName}.live.cursor';

/// Network changes, as connectivity_plus reports them. Tests override it
/// with their own stream.
final networkChangesProvider = Provider<Stream<List<ConnectivityResult>>>(
  (ref) => Connectivity().onConnectivityChanged,
);

/// One signed-in session's offline store: the database, the sync engine
/// feeding it and the outbox draining it.
final class StoreSession {
  StoreSession({
    required this.store,
    required this.engine,
    required this.outbox,
    required this.persistent,
  });

  final LocalStore store;
  final SyncEngine engine;
  final Outbox outbox;

  /// False when the encrypted file could not be opened: everything still
  /// works, in memory, for this run.
  final bool persistent;
}

/// The open store, or null while signed out (or while it opens).
final storeRuntimeProvider = NotifierProvider<StoreRuntime, StoreSession?>(
  StoreRuntime.new,
);

final localStoreProvider = Provider<LocalStore?>(
  (ref) => ref.watch(storeRuntimeProvider)?.store,
);

final outboxProvider = Provider<Outbox?>(
  (ref) => ref.watch(storeRuntimeProvider)?.outbox,
);

final syncEngineProvider = Provider<SyncEngine?>(
  (ref) => ref.watch(storeRuntimeProvider)?.engine,
);

/// Opens the store when someone signs in and wipes it when the session
/// ends (specs/v20.md §6.1): sign-out, a 401 with a session code, a live
/// ticket refused with one (`session.revoked`, `member.closed`,
/// `company.closed` end there). A cold start with no token wipes whatever
/// an earlier run left, so the next account never sees the last one's
/// data. Opens and wipes run one after another, never at once.
class StoreRuntime extends Notifier<StoreSession?> {
  Future<void> _chain = Future<void>.value();
  StoreSession? _session;
  void Function()? _offNotes;
  void Function()? _offStatus;

  /// Where store errors are written (codes and types only, never a body).
  /// Tests swap it to read what would reach logcat.
  @visibleForTesting
  static void Function(String line) log = _debugLog;

  static void _debugLog(String line) => debugPrint(line);

  /// A batch that fails again this soon after a rewind does not rewind the
  /// channel again (L78(2)).
  static const Duration rewindEvery = Duration(seconds: 30);

  /// What the chain will leave: open (true), wiped (false), unknown (null).
  bool? _target;

  @override
  StoreSession? build() {
    ref
      ..listen(sessionControllerProvider, (_, _) => _sync())
      ..onDispose(() {
        _target = null;
        final session = _session;
        _session = null;
        _detach();
        if (session != null) unawaited(_close(session, closeDb: true));
      });
    scheduleMicrotask(_sync);
    return null;
  }

  /// The store, once open; null when signed out or it could not open.
  Future<StoreSession?> ready() async {
    _sync();
    await _chain;
    return _session;
  }

  /// App foreground: finish a reload left over, refresh a stale list, send
  /// what is waiting (§6.3.6).
  Future<void> foreground() => _both((s) => s.engine.foreground());

  /// Network back (core §3.10): the same as foreground.
  Future<void> networkBack() => _both((s) => s.engine.foreground());

  Future<void> _both(Future<void> Function(StoreSession s) sync) async {
    final s = _session;
    if (s == null) return;
    unawaited(s.outbox.run());
    try {
      await sync(s);
    } on Object catch (e, st) {
      _report(e, st);
    }
  }

  void _sync() {
    if (!ref.mounted) return;
    final session = ref.read(sessionControllerProvider).value;
    switch (session) {
      case SessionSignedIn() when _target != true:
        _target = true;
        _chain = _step(_chain, _open);
      case SessionSignedOut() when _target != false:
        _target = false;
        _chain = _step(_chain, _wipe);
      default:
        break;
    }
  }

  /// Runs [step] after [chain]. A step that throws is reported and the
  /// chain goes on, so a later sign-out still wipes (a1b #20).
  static Future<void> _step(Future<void> chain, Future<void> Function() step) =>
      chain.then((_) => step()).catchError(_report);

  Future<void> _open() async {
    if (_session != null) return;
    final keeper = ref.read(storeKeeperProvider);
    final OpenedStore opened;
    try {
      opened = await keeper.open();
    } on Object catch (e, st) {
      // No folder, no Keystore: the app runs on the network alone.
      _report(e, st);
      return;
    }
    if (!ref.mounted || _target != true) {
      await keeper.wipe();
      return;
    }
    final kind = ref.read(appEnvironmentProvider).kind;
    final store = LocalStore(opened.db);
    try {
      await store.migrateCursorFrom(
        ref.read(keyValueStoreProvider),
        legacyCursorKey(kind),
      );
    } on Object catch (e, st) {
      _report(e, st);
    }
    final client = ref.read(liveClientProvider);
    final deps = ref.read(liveDepsProvider);
    final chat = ref.read(chatSourceProvider);
    final tasks = ref.read(tasksApiProvider);
    final cursor = ref.read(liveCursorHolderProvider);
    int? lastRewind;
    final engine = SyncEngine(
      store: store,
      tasks: tasks,
      chat: chat,
      serverOffsetMs: () =>
          client.clock == null ? null : client.serverNow() - deps.now(),
      liveDown: () => liveIsDown(client.status),
      // The channel's cursor ran past a batch that rolled back: it goes
      // back to the stored one and replays from there at once (L78(2));
      // the engine also resyncs over REST. A write that keeps failing (a
      // full disk) would replay and fail again: at most one rewind per
      // [rewindEvery], the resync covers the rest.
      onBatchFailed: () {
        final now = deps.now();
        final last = lastRewind;
        if (last != null && now - last < rewindEvery.inMilliseconds) return;
        lastRewind = now;
        unawaited(
          store.readCursor().then((stored) {
            cursor.value = stored;
            client.rewind(stored);
          }, onError: _report),
        );
      },
      onError: _report,
    );
    final outbox = Outbox(
      store: store,
      chat: chat,
      tasks: tasks,
      selfMemberId: kind == AppKind.member ? _selfMemberId(store) : null,
      // Only a server that says it de-duplicates `client_ref` gets a chat
      // line again without a read after a dropped connection (L78(1)).
      chatRefDedupe: () => ref.read(versionGateProvider).chatClientRefDedupe,
      onError: _report,
    );
    try {
      cursor.value = await store.readCursor();
    } on Object catch (e, st) {
      _report(e, st);
    }
    // A new (or reset) store: the channel forgets any cursor an earlier
    // session of this run left in memory and takes the store's (L78(2)).
    client.rewind(cursor.value);
    cursor.sink = engine.onCursor;
    _offNotes = client.on(engine.onNote);
    // Live off or REST fallback: nothing will arrive live, so the store
    // catches up over REST (core §7.3, a1b #1, #13).
    var wasDown = liveWentOff(client.status);
    _offStatus = client.onStatus((status) {
      final down = liveWentOff(status);
      if (down && !wasDown) engine.liveWentDown();
      wasDown = down;
    });
    final session = StoreSession(
      store: store,
      engine: engine,
      outbox: outbox,
      persistent: opened.persistent,
    );
    _session = session;
    state = session;
    unawaited(engine.start().catchError(_report));
    unawaited(outbox.run());
  }

  Future<void> _wipe() async {
    final session = _session;
    _session = null;
    _detach();
    if (ref.mounted) state = null;
    if (session != null) await _close(session);
    await ref.read(storeKeeperProvider).wipe();
    try {
      // A cursor from before the store, never moved (signed out first).
      await ref
          .read(keyValueStoreProvider)
          .delete(legacyCursorKey(ref.read(appEnvironmentProvider).kind));
    } on Object {
      // Storage blocked: the next store's migration deletes it.
    }
  }

  void _detach() {
    _offNotes?.call();
    _offNotes = null;
    _offStatus?.call();
    _offStatus = null;
    if (ref.mounted) {
      final cursor = ref.read(liveCursorHolderProvider);
      cursor
        ..value = null
        ..sink = null;
    }
  }

  /// Stops the engine and outbox. The wipe closes the database itself;
  /// an app shutting down closes it here.
  Future<void> _close(StoreSession s, {bool closeDb = false}) async {
    try {
      await s.outbox.dispose();
      await s.engine.dispose();
      if (closeDb) await s.store.db.close();
    } on Object catch (e, st) {
      _report(e, st);
    }
  }

  /// This member's id, for finding an own line after a lost answer; read
  /// once from `/api/member/me/` and kept in the store.
  Future<int?> Function() _selfMemberId(LocalStore store) {
    int? known;
    return () async {
      if (known != null) return known;
      final cached = int.tryParse(await store.kvGet(StoreKeys.selfId) ?? '');
      if (cached != null) return known = cached;
      try {
        final me = await ref.read(memberSessionsApiProvider).me();
        known = me.member.id;
        await store.kvSet(StoreKeys.selfId, '$known');
        return known;
      } on Object {
        return null;
      }
    };
  }

  /// Never a token or a body: only the error's type and code reach the
  /// log (release builds write it to logcat), a1b #14.
  static void _report(Object error, StackTrace stack) =>
      log('zinwe store: ${describeStoreError(error)}');
}

/// A store or sync error as a line safe for logs: its type and its codes.
/// Never its message: a SQLite error's text carries the SQL and its
/// parameters (chat bodies, task JSON, outbox payloads).
String describeStoreError(Object error) {
  var e = error;
  for (var i = 0; i < 4; i++) {
    if (e is DriftRemoteException) {
      e = e.remoteCause;
    } else if (e is ProviderException) {
      e = e.exception;
    } else {
      break;
    }
  }
  return switch (e) {
    SqliteException(:final extendedResultCode) =>
      'SqliteException($extendedResultCode)',
    HttpStatusError(:final statusCode, :final code) =>
      'HttpStatusError($statusCode, ${code ?? '-'})',
    NetworkError(:final failure) => 'NetworkError(${failure.name})',
    ApiError(:final code) => '${e.runtimeType}(${code ?? '-'})',
    _ => '${e.runtimeType}',
  };
}

/// Live updates are not coming in: live off for the company, REST fallback,
/// or waiting between failed tickets. Foreground then walks
/// `changed_since` instead of trusting the channel.
bool liveIsDown(LiveStatus s) =>
    s.phase == LivePhase.off ||
    s.phase == LivePhase.waiting ||
    (s.phase == LivePhase.polling && s.transport == LiveTransport.rest);

/// The channel settled into "no live updates": off, or polling on REST.
/// (Waiting between tickets is a passing state and is left to foreground.)
bool liveWentOff(LiveStatus s) =>
    s.phase == LivePhase.off ||
    (s.phase == LivePhase.polling && s.transport == LiveTransport.rest);

/// The live cursor in memory, read from the store before the channel
/// starts; every move goes to [sink] (the sync engine), which writes it in
/// the same transaction as the events it follows (core §3.8).
final class LiveCursorHolder {
  StoredCursor? value;
  void Function(StoredCursor cursor)? sink;
}

final liveCursorHolderProvider = Provider<LiveCursorHolder>(
  (ref) => LiveCursorHolder(),
);

/// [LiveDeps] whose cursor is the [LiveCursorHolder]'s.
final class HeldCursorDeps implements LiveDeps {
  HeldCursorDeps(this.inner, this.cursor);

  final LiveDeps inner;
  final LiveCursorHolder cursor;

  @override
  StoredCursor? loadCursor() => cursor.value;

  @override
  void saveCursor(StoredCursor value) {
    cursor.value = value;
    cursor.sink?.call(value);
  }

  @override
  Future<HttpResult> requestTicket() => inner.requestTicket();

  @override
  Future<HttpResult> requestConfig() => inner.requestConfig();

  @override
  Future<HttpResult> poll(
    String url,
    String ticket,
    String? after,
    LiveAbort abort,
  ) => inner.poll(url, ticket, after, abort);

  @override
  LiveSocket openSocket(String url, LiveSocketHandlers handlers) =>
      inner.openSocket(url, handlers);

  @override
  Object setTimer(void Function() fn, int ms) => inner.setTimer(fn, ms);

  @override
  void clearTimer(Object handle) => inner.clearTimer(handle);

  @override
  int now() => inner.now();

  @override
  double random() => inner.random();
}

/// True when [results] has any way out.
bool isOnline(List<ConnectivityResult> results) =>
    results.any((r) => r != ConnectivityResult.none);
