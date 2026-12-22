import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../device/device_identity.dart';
import '../env/app_kind.dart';
import '../live/live_client.dart';
import '../live/live_runtime.dart';
import '../live/types.dart';
import '../providers.dart';
import '../session/session_controller.dart';
import '../session/session_state.dart';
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
        _chain = _chain.then((_) => _open());
      case SessionSignedOut() when _target != false:
        _target = false;
        _chain = _chain.then((_) => _wipe());
      default:
        break;
    }
  }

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
    final engine = SyncEngine(
      store: store,
      tasks: tasks,
      chat: chat,
      serverOffsetMs: () =>
          client.clock == null ? null : client.serverNow() - deps.now(),
      onError: _report,
    );
    final outbox = Outbox(
      store: store,
      chat: chat,
      tasks: tasks,
      selfMemberId: kind == AppKind.member ? _selfMemberId(store) : null,
      onError: _report,
    );
    final cursor = ref.read(liveCursorHolderProvider);
    try {
      cursor.value = await store.readCursor();
    } on Object catch (e, st) {
      _report(e, st);
    }
    cursor.sink = engine.onCursor;
    _offNotes = client.on(engine.onNote);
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

  static void _report(Object error, StackTrace stack) {
    // Never a token or a body: errors here carry codes and statuses only.
    debugPrint('zinwe store: $error');
  }
}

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
