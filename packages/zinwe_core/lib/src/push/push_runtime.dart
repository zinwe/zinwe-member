import 'dart:async';
import 'dart:ui' show PlatformDispatcher, PluginUtilities;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zinwe_api/zinwe_api.dart';

import '../device/device_identity.dart';
import '../env/app_kind.dart';
import '../live/live_runtime.dart';
import '../providers.dart';
import '../session/consent_gate.dart';
import '../session/session_controller.dart';
import '../session/session_state.dart';
import '../session/version_gate.dart';
import 'notify_bridge.dart';
import 'push_background.dart';
import 'push_channels.dart';
import 'push_data.dart';
import 'push_guard.dart';
import 'push_link.dart';
import 'push_messaging.dart';

/// The push service. Apps override it with `FirebasePushMessaging()`;
/// the default (and tests) have none.
final pushMessagingProvider = Provider<PushMessaging>(
  (ref) => const NoPushMessaging(),
);

/// The phone's notification side (zinwe_core's Android plugin).
final notifyBridgeProvider = Provider<NotifyBridge>(
  (ref) => const MethodChannelNotifyBridge(),
);

/// The raw callback handle of [zinweNotifyDispatcher]; null where Flutter
/// cannot name it (tests).
final notifyDispatcherHandleProvider = Provider<int?>(
  (ref) =>
      PluginUtilities.getCallbackHandle(zinweNotifyDispatcher)?.toRawHandle(),
);

/// Where the person asked to go by tapping a notification; the app's
/// router takes it ([PushOpen.take]) and opens the screen.
final pushOpenProvider = NotifierProvider<PushOpen, PushTarget?>(PushOpen.new);

class PushOpen extends Notifier<PushTarget?> {
  @override
  PushTarget? build() => null;

  void open(PushTarget target) => state = target;

  /// The waiting target, once.
  PushTarget? take() {
    final t = state;
    state = null;
    return t;
  }
}

/// Where push stands on this phone.
enum PushStatus {
  /// Not started yet, or signed out.
  idle,

  /// This build has no push (no Firebase config): live channel only.
  unavailable,

  /// The phone said no to notifications.
  denied,

  /// The server has this install's token.
  registered,

  /// The server has no Firebase set up (`settings.enabled` false).
  serverOff,
}

final pushRuntimeProvider = NotifierProvider<PushRuntime, PushStatus>(
  PushRuntime.new,
);

/// MB6 (specs/v20.md §3, core §5): creates the channels, registers this
/// install's FCM token while signed in (members: once the notice is
/// accepted; never while an update is required), sends a rotated token
/// again, forgets the token on sign-out, wakes the live channel when a
/// push says there is news, and turns a tapped push into a [PushTarget].
class PushRuntime extends Notifier<PushStatus> {
  final List<StreamSubscription<Object?>> _subs = [];
  bool _started = false;
  bool _available = false;
  bool _asked = false;
  String? _sentToken;
  Future<void> _chain = Future<void>.value();

  AppKind get _app => ref.read(appEnvironmentProvider).kind;

  @override
  PushStatus build() {
    ref
      ..listen(sessionControllerProvider, (_, _) => _sync())
      ..listen(versionGateProvider, (_, _) => _sync())
      ..onDispose(() {
        for (final s in _subs) {
          unawaited(s.cancel());
        }
        _subs.clear();
      });
    if (ref.read(appEnvironmentProvider).kind == AppKind.member) {
      ref.listen(consentGateProvider, (_, _) => _sync());
    }
    scheduleMicrotask(() => unawaited(_start()));
    return PushStatus.idle;
  }

  /// Done once the start (channels, Firebase, a launch link) has run and
  /// any registration it began has ended. For tests and the app's first
  /// frame.
  Future<void> get settled async {
    for (var i = 0; !_started && ref.mounted && i < 10000; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    await _chain;
  }

  Future<void> _start() async {
    final bridge = ref.read(notifyBridgeProvider);
    final messaging = ref.read(pushMessagingProvider);
    try {
      await bridge.createChannels(pushChannelsFor(_app));
      final handle = ref.read(notifyDispatcherHandleProvider);
      if (handle != null) await bridge.setBackgroundEntry(handle, _app);
    } on Object catch (e) {
      debugPrintType(e);
    }
    try {
      _available = await messaging.init();
    } on Object catch (e) {
      debugPrintType(e);
      _available = false;
    }
    if (!ref.mounted) return;
    if (_available) {
      _subs
        ..add(messaging.tokenRefresh.listen((t) => _sync(token: t)))
        ..add(messaging.foreground.listen(_onForeground))
        ..add(messaging.opened.listen(_onOpened));
      try {
        final first = await messaging.initial();
        if (first != null) _onOpened(first);
      } on Object catch (e) {
        debugPrintType(e);
      }
    } else {
      state = PushStatus.unavailable;
    }
    await _takeLaunchLink();
    _started = true;
    _sync();
  }

  /// The app came back to the front: a notification drawn by the app may
  /// have brought it, and a registration that failed is tried again.
  Future<void> resumed() async {
    if (!_started) return;
    await _takeLaunchLink();
    _sync();
  }

  Future<void> _takeLaunchLink() async {
    try {
      final launch = await ref.read(notifyBridgeProvider).takeLaunchLink();
      if (launch != null && ref.mounted) {
        _open(resolvePushLink(_app, launch.link, pushKind: launch.kind));
      }
    } on Object catch (e) {
      debugPrintType(e);
    }
  }

  bool get _allowed {
    if (ref.read(sessionControllerProvider).value is! SessionSignedIn) {
      return false;
    }
    if (ref.read(versionGateProvider).required) return false;
    if (_app == AppKind.member) {
      final consent = ref.read(consentGateProvider);
      // PUT is consent-gated for members (core §5.1).
      if (consent.needed || !consent.checked) return false;
    }
    return true;
  }

  void _sync({String? token}) {
    if (!_started || !ref.mounted) return;
    final signedOut =
        ref.read(sessionControllerProvider).value is SessionSignedOut;
    _chain = _chain.then((_) async {
      if (!ref.mounted) return;
      if (signedOut) {
        await _forget();
      } else if (_available && _allowed) {
        // A clean-up the last sign-out left goes first: its FCM delete must
        // not hit the token about to be registered for this person.
        if (token == null) await _cleanUp();
        await _register(token);
      }
    });
  }

  PushAudience get _audience => PushAudience(
    app: _app,
    tokens: ref.read(tokenStoreProvider),
    store: ref.read(keyValueStoreProvider),
  );

  PushCleanup get _cleanup =>
      PushCleanup(ref.read(keyValueStoreProvider), _app);

  /// Finishes what a sign-out left (a1c #14): the server part with the old
  /// session's token (a 401 means it is gone already), then the FCM token.
  /// What still fails is kept for the next start or resume.
  Future<void> _cleanUp() async {
    final PendingCleanup? p;
    try {
      p = await _cleanup.pending();
    } on Object catch (e) {
      debugPrintType(e);
      return;
    }
    if (p == null || !ref.mounted) return;
    var server = p.server;
    var fcm = p.fcm;
    final token = p.token;
    if (server && token != null) {
      try {
        await ref.read(cleanupSignOutProvider)(token);
        server = false;
      } on UnauthorizedError {
        server = false;
      } on Object catch (e) {
        debugPrintType(e);
      }
    }
    if (!ref.mounted) return;
    if (fcm) {
      if (!_available) {
        fcm = false;
      } else {
        try {
          await ref.read(pushMessagingProvider).deleteToken();
          fcm = false;
        } on Object catch (e) {
          debugPrintType(e);
        }
      }
    }
    try {
      await _cleanup.save(server: server, fcm: fcm);
    } on Object catch (e) {
      debugPrintType(e);
    }
  }

  Future<void> _register(String? fresh) async {
    final messaging = ref.read(pushMessagingProvider);
    try {
      if (!_asked) {
        _asked = true;
        if (!await messaging.requestPermission()) {
          state = PushStatus.denied;
          // The server still gets the token: the person may allow
          // notifications later in the phone's settings.
        }
      }
      final token = fresh ?? await messaging.token();
      if (token == null || token.isEmpty || token == _sentToken) return;
      final env = ref.read(appEnvironmentProvider);
      final reg = await ref
          .read(pushApiProvider)
          .register(
            app: _app.apiName,
            installId: await ref.read(installIdProvider).get(),
            fcmToken: token,
            appVersion: env.appVersion,
            locale: PlatformDispatcher.instance.locale.toLanguageTag(),
          );
      _sentToken = token;
      if (!ref.mounted) return;
      // The row now belongs to this person (core C20): whatever an earlier
      // sign-out left on it no longer reaches anyone.
      try {
        await _cleanup.clear();
      } on Object catch (e) {
        debugPrintType(e);
      }
      unawaited(_rememberSubject());
      if (!ref.mounted) return;
      if (state != PushStatus.denied) {
        state = (reg.settings?.enabled ?? true)
            ? PushStatus.registered
            : PushStatus.serverOff;
      }
    } on ApiError catch (e) {
      // Tried again on the next resume, sign-in or token change.
      debugPrintType(e);
    } on Object catch (e) {
      debugPrintType(e);
    }
  }

  /// Keeps the subject this install is registered for, so a data-only push
  /// for anyone else is drawn hidden (a1c #13).
  Future<void> _rememberSubject() async {
    try {
      final subject = await ref.read(pushSubjectReaderProvider)();
      if (subject != null && ref.mounted) await _audience.remember(subject);
    } on Object catch (e) {
      debugPrintType(e);
    }
  }

  Future<void> _forget() async {
    _sentToken = null;
    _asked = false;
    if (ref.mounted && state != PushStatus.unavailable) {
      state = PushStatus.idle;
    }
    try {
      await _audience.forget();
    } on Object catch (e) {
      debugPrintType(e);
    }
    // The server row went with the session (member logout) or with the
    // DELETE the sign-out sent (Business, L54); a part that failed was
    // written down at sign-out and is sent again here, on every start and
    // resume while signed out. A new FCM token for whoever signs in next.
    await _cleanUp();
  }

  void _onForeground(PushData data) {
    // A reason to catch up, never stored (C44).
    if (data.cursor != null && ref.mounted) {
      ref.read(liveRuntimeProvider.notifier).wake();
    }
    // An owner's ask is drawn even in front: the actions live on it.
    if (data.dataOnly) {
      unawaited(
        showDataOnly(
          data,
          ref.read(notifyBridgeProvider),
          audience: _audience,
        ).catchError(debugPrintType),
      );
    }
  }

  void _onOpened(PushData data) {
    if (!ref.mounted) return;
    _open(resolvePushLink(_app, data.link, pushKind: data.kind));
  }

  void _open(PushTarget target) =>
      ref.read(pushOpenProvider.notifier).open(target);
}

/// Keeps push running and hands each tapped notification to [onOpen]. Put
/// it once above the app's router, inside the ProviderScope.
class PushHost extends ConsumerStatefulWidget {
  const PushHost({required this.onOpen, required this.child, super.key});

  final void Function(PushTarget target) onOpen;
  final Widget child;

  @override
  ConsumerState<PushHost> createState() => _PushHostState();
}

class _PushHostState extends ConsumerState<PushHost> {
  late final AppLifecycleListener _listener;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(
      onResume: () =>
          unawaited(ref.read(pushRuntimeProvider.notifier).resumed()),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _deliver());
  }

  /// Hands the waiting target over only once the gates let the person in
  /// (a1c #3): signed in, no update required and, for members, the notice
  /// checked and accepted. Until then the target waits; a sign-out drops
  /// it (the next person must not land on the last one's chat).
  void _deliver() {
    if (!mounted || ref.read(pushOpenProvider) == null) return;
    switch (pushGate(ref)) {
      case PushGate.closed:
        ref.read(pushOpenProvider.notifier).take();
      case PushGate.waiting:
        return;
      case PushGate.open:
        final target = ref.read(pushOpenProvider.notifier).take();
        if (target != null) widget.onOpen(target);
    }
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  void _later() =>
      WidgetsBinding.instance.addPostFrameCallback((_) => _deliver());

  @override
  Widget build(BuildContext context) {
    ref
      ..watch(pushRuntimeProvider)
      ..listen(pushOpenProvider, (_, next) {
        if (next != null) _later();
      })
      // A target that waited for a gate goes once the gate opens.
      ..listen(sessionControllerProvider, (_, _) => _later())
      ..listen(versionGateProvider, (_, _) => _later());
    if (ref.read(appEnvironmentProvider).kind == AppKind.member) {
      ref.listen(consentGateProvider, (_, _) => _later());
    }
    return widget.child;
  }
}

/// Whether a tapped notification's screen may open now.
enum PushGate {
  /// Signed in, nothing in the way.
  open,

  /// The session is loading, the notice check has not answered, the notice
  /// waits for "I agree", or an update is required: keep the target.
  waiting,

  /// Signed out: drop the target.
  closed,
}

/// Where the gates stand for a tapped notification (§3.2 on top of the
/// router's own redirect, core §4.5, §6).
PushGate pushGate(WidgetRef ref) {
  final session = ref.read(sessionControllerProvider);
  final value = session.value;
  if (value is SessionSignedOut || (value == null && session.hasError)) {
    return PushGate.closed;
  }
  if (value is! SessionSignedIn) return PushGate.waiting;
  if (ref.read(versionGateProvider).required) return PushGate.waiting;
  if (ref.read(appEnvironmentProvider).kind == AppKind.member) {
    final consent = ref.read(consentGateProvider);
    if (!consent.checked || consent.needed) return PushGate.waiting;
  }
  return PushGate.open;
}
