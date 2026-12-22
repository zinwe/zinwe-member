import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zinwe_api/zinwe_api.dart';

import '../providers.dart';
import '../session/consent_gate.dart';
import '../session/session_controller.dart';
import '../session/session_state.dart';
import '../session/version_gate.dart';
import '../store/store_runtime.dart';
import 'io_live_deps.dart';
import 'live_client.dart';
import 'machine.dart';
import 'types.dart';

/// The live transports. Tests swap in `FakeLiveServer.deps()`.
final liveDepsProvider = Provider<LiveDeps>((ref) {
  final env = ref.watch(appEnvironmentProvider);
  return IoLiveDeps(
    api: ref.watch(liveApiProvider),
    apiBase: env.apiBaseUrl,
    appHeader: env.identity.headerValue,
    client: env.platform,
  );
});

/// The one live client for the app. Its cursor lives in the encrypted
/// store (specs/v20.md §6.1 `kv`), written with the events it follows.
final liveClientProvider = Provider<LiveClient>((ref) {
  final env = ref.watch(appEnvironmentProvider);
  final client = LiveClient(
    HeldCursorDeps(
      ref.watch(liveDepsProvider),
      ref.watch(liveCursorHolderProvider),
    ),
    LiveClientInfo(app: env.platform, version: env.appVersion),
  );
  ref.onDispose(client.stop);
  return client;
});

final liveRuntimeProvider = NotifierProvider<LiveRuntime, LiveStatus>(
  LiveRuntime.new,
);

/// Everything the live channel tells screens: events, reloads, typing.
/// Sign-out, update and notice signals are handled here and not repeated.
final liveNotesProvider = StreamProvider<LiveNote>(
  (ref) => ref.watch(liveRuntimeProvider.notifier).notes,
);

/// Runs the live channel while it makes sense: signed in, notice accepted,
/// version allowed, app in the foreground. It turns the channel's signals
/// into app state (sign out, update screen, notice step).
///
/// Paused apps stop the channel; on resume it starts again from the saved
/// cursor and replays what was missed (core §3.10 "app foreground").
class LiveRuntime extends Notifier<LiveStatus> {
  final StreamController<LiveNote> _notes = StreamController.broadcast();
  bool _paused = false;
  bool _running = false;
  int _startSeq = 0;
  List<ConnectivityResult>? _network;

  Stream<LiveNote> get notes => _notes.stream;

  @override
  LiveStatus build() {
    final client = ref.watch(liveClientProvider);
    final offNote = client.on(_onNote);
    final offStatus = client.onStatus((s) {
      if (ref.mounted) state = s;
    });
    final network = ref
        .watch(networkChangesProvider)
        .listen(_onNetwork, onError: (Object _) {});
    ref
      // Keeps the store open while the channel runs.
      ..listen(storeRuntimeProvider, (_, _) {})
      ..onDispose(() {
        offNote();
        offStatus();
        unawaited(network.cancel());
        _running = false;
        _startSeq++;
        unawaited(_notes.close());
      })
      ..listen(sessionControllerProvider, (_, _) => _sync())
      ..listen(consentGateProvider, (_, _) => _sync())
      ..listen(versionGateProvider, (_, _) => _sync());
    scheduleMicrotask(_sync);
    return client.status;
  }

  /// The app went to the background.
  void paused() {
    _paused = true;
    _sync();
  }

  /// The app came back: start again (replaying from the cursor) and probe
  /// a socket that may have gone quiet.
  void resumed() {
    _paused = false;
    _sync();
    if (_running) ref.read(liveClientProvider).visible();
    unawaited(ref.read(storeRuntimeProvider.notifier).foreground());
  }

  /// Network back or changed: reconnect at once (core §3.10), send what
  /// the outbox holds and catch up what a stale list missed. Called on
  /// every connectivity change that leaves a way out (wifi ↔ mobile too:
  /// the old socket is on the network that went away).
  void wake() {
    if (_running) ref.read(liveClientProvider).wake();
    unawaited(ref.read(storeRuntimeProvider.notifier).networkBack());
  }

  void _onNetwork(List<ConnectivityResult> results) {
    final before = _network;
    _network = results;
    // The first report is how things stand at start, not a change.
    if (before == null) return;
    if (!isOnline(results) || setEquals(before.toSet(), results.toSet())) {
      return;
    }
    wake();
  }

  bool get _wanted {
    final session = ref.read(sessionControllerProvider).value;
    final consent = ref.read(consentGateProvider);
    // `checked`: on a cold start the first notice check must answer (or
    // time out) before a ticket is taken.
    return !_paused &&
        session is SessionSignedIn &&
        consent.checked &&
        !consent.needed &&
        !ref.read(versionGateProvider).required;
  }

  void _sync() {
    if (!ref.mounted) return;
    final client = ref.read(liveClientProvider);
    final session = ref.read(sessionControllerProvider).value;
    if (_wanted && !_running) {
      _running = true;
      final seq = ++_startSeq;
      unawaited(_start(client, seq));
    } else if (!_wanted && _running) {
      _running = false;
      _startSeq++;
      // A pause keeps any rate-limit hold or live-off recheck for the next
      // start; a sign-out forgets them with the session.
      client.stop(forget: session is SessionSignedOut);
    }
    if (session is SessionSignedOut) {
      // The store runtime wipes the stored cursor with the store.
      ref.read(liveCursorHolderProvider).value = null;
    }
  }

  Future<void> _start(LiveClient client, int seq) async {
    // The store opens (and its cursor loads) before the first ticket, so
    // the channel resumes where this phone stopped. No store: the channel
    // starts from the server's head.
    try {
      await ref.read(storeRuntimeProvider.notifier).ready();
    } on Object {
      // Never blocks live.
    }
    if (!ref.mounted || seq != _startSeq) return;
    client.start();
  }

  void _onNote(LiveNote note) {
    switch (note) {
      // The three terminal signals: change app state; `_sync` then stops
      // the channel because it is no longer wanted.
      case SignedOutNote(:final code):
        unawaited(
          ref.read(sessionControllerProvider.notifier).serverEnded(code),
        );
      case UpdateRequiredNote(:final info):
        final body = info is Map ? info : const <String, Object?>{};
        String? text(String key) {
          final v = body[key];
          return v is String ? v : null;
        }

        ref
            .read(zinweHttpProvider)
            .reportUpdateRequired(
              UpdateRequiredError(
                code: 'update_required',
                detail: text('detail'),
                minVersion: text('min_version'),
                latestVersion: text('latest_version'),
                storeUrl: text('store_url'),
              ),
            );
      case ConsentRequiredNote():
        unawaited(ref.read(consentGateProvider.notifier).require());
      case _:
        if (!_notes.isClosed) _notes.add(note);
    }
  }
}

/// Tells the live channel when the app goes to the background and comes
/// back. Put it once above the app's router.
class LiveLifecycle extends ConsumerStatefulWidget {
  const LiveLifecycle({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<LiveLifecycle> createState() => _LiveLifecycleState();
}

class _LiveLifecycleState extends ConsumerState<LiveLifecycle> {
  late final AppLifecycleListener _listener;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(
      onPause: () => ref.read(liveRuntimeProvider.notifier).paused(),
      onResume: () => ref.read(liveRuntimeProvider.notifier).resumed(),
    );
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Keeps the runtime alive while the app runs.
    ref.watch(liveRuntimeProvider);
    return widget.child;
  }
}
