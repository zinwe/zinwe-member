import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../session/consent_gate.dart';
import '../session/session_controller.dart';
import '../session/session_state.dart';
import '../session/version_gate.dart';

/// Routes every app has. Each app adds its own signed-in routes.
abstract final class ZinweRoutes {
  /// Shown while the session loads from secure storage.
  static const String splash = '/splash';

  /// The signed-out screen.
  static const String signIn = '/sign-in';

  /// The first signed-in screen.
  static const String home = '/';

  /// The member notice step (core §4.5), signed in only.
  static const String consent = '/consent';

  /// "Update Zinwe" (core §6), shown over everything when required.
  static const String update = '/update';
}

/// The session rule for every route, kept pure so it is easy to test:
///
/// * [updateRequired] → the update screen, whatever else is true;
/// * session still loading → splash;
/// * signed out (or the session could not be read) → sign-in;
/// * signed in while the opening notice check has not answered yet
///   ([consentChecked] false) → splash;
/// * signed in with the notice to accept ([consentNeeded]) → consent;
/// * signed in but on splash, sign-in, or a gate that no longer applies →
///   [home];
/// * otherwise stay.
String? sessionRedirect({
  required AsyncValue<SessionState> session,
  required String path,
  String home = ZinweRoutes.home,
  bool consentNeeded = false,
  bool consentChecked = true,
  bool updateRequired = false,
}) {
  if (updateRequired) {
    return path == ZinweRoutes.update ? null : ZinweRoutes.update;
  }
  final value = session.value;
  if (value == null && !session.hasError) {
    return path == ZinweRoutes.splash ? null : ZinweRoutes.splash;
  }
  if (value is SessionSignedIn) {
    if (!consentChecked && !consentNeeded) {
      return path == ZinweRoutes.splash ? null : ZinweRoutes.splash;
    }
    if (consentNeeded) {
      return path == ZinweRoutes.consent ? null : ZinweRoutes.consent;
    }
    const gates = {
      ZinweRoutes.splash,
      ZinweRoutes.signIn,
      ZinweRoutes.consent,
      ZinweRoutes.update,
    };
    return gates.contains(path) ? home : null;
  }
  return path == ZinweRoutes.signIn ? null : ZinweRoutes.signIn;
}

/// Builds the app's router with the shared signed-in / signed-out redirect.
///
/// Call it from the app's own router provider so the router lives as long as
/// that provider:
///
/// ```dart
/// final appRouterProvider = Provider<GoRouter>((ref) => createZinweRouter(
///   ref,
///   splashBuilder: (context, state) => const SplashScreen(),
///   signInBuilder: (context, state) => const SignInScreen(),
///   signedInRoutes: [GoRoute(path: '/', builder: …)],
/// ));
/// ```
GoRouter createZinweRouter(
  Ref ref, {
  required GoRouterWidgetBuilder splashBuilder,
  required GoRouterWidgetBuilder signInBuilder,
  required List<RouteBase> signedInRoutes,
  GoRouterWidgetBuilder? consentBuilder,
  GoRouterWidgetBuilder? updateBuilder,
  String home = ZinweRoutes.home,
  bool debugLogDiagnostics = false,
}) {
  final session = ValueNotifier<AsyncValue<SessionState>>(
    ref.read(sessionControllerProvider),
  );
  ref.listen<AsyncValue<SessionState>>(
    sessionControllerProvider,
    (_, next) => session.value = next,
  );
  // The gates only apply when the app has their screens.
  final consent = ValueNotifier<bool>(false);
  final consentChecked = ValueNotifier<bool>(true);
  final update = ValueNotifier<bool>(false);
  if (consentBuilder != null) {
    ref.listen<ConsentGateState>(consentGateProvider, (_, next) {
      consent.value = next.needed;
      consentChecked.value = next.checked;
    }, fireImmediately: true);
  }
  if (updateBuilder != null) {
    ref.listen<VersionGateState>(
      versionGateProvider,
      (_, next) => update.value = next.required,
      fireImmediately: true,
    );
  }
  final refresh = Listenable.merge([session, consent, consentChecked, update]);

  final router = GoRouter(
    initialLocation: ZinweRoutes.splash,
    refreshListenable: refresh,
    debugLogDiagnostics: debugLogDiagnostics,
    redirect: (context, state) => sessionRedirect(
      session: session.value,
      path: state.matchedLocation,
      home: home,
      consentNeeded: consent.value,
      consentChecked: consentChecked.value,
      updateRequired: update.value,
    ),
    routes: [
      GoRoute(path: ZinweRoutes.splash, builder: splashBuilder),
      GoRoute(path: ZinweRoutes.signIn, builder: signInBuilder),
      if (consentBuilder != null)
        GoRoute(path: ZinweRoutes.consent, builder: consentBuilder),
      if (updateBuilder != null)
        GoRoute(path: ZinweRoutes.update, builder: updateBuilder),
      ...signedInRoutes,
    ],
  );
  ref.onDispose(() {
    router.dispose();
    session.dispose();
    consent.dispose();
    consentChecked.dispose();
    update.dispose();
  });
  return router;
}
