import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../session/session_controller.dart';
import '../session/session_state.dart';

/// Routes every app has. Each app adds its own signed-in routes.
abstract final class ZinweRoutes {
  /// Shown while the session loads from secure storage.
  static const String splash = '/splash';

  /// The signed-out screen.
  static const String signIn = '/sign-in';

  /// The first signed-in screen.
  static const String home = '/';
}

/// The session rule for every route, kept pure so it is easy to test:
///
/// * session still loading → splash;
/// * signed out (or the session could not be read) → sign-in;
/// * signed in but on splash or sign-in → [home];
/// * otherwise stay.
String? sessionRedirect({
  required AsyncValue<SessionState> session,
  required String path,
  String home = ZinweRoutes.home,
}) {
  final value = session.value;
  if (value == null && !session.hasError) {
    return path == ZinweRoutes.splash ? null : ZinweRoutes.splash;
  }
  if (value is SessionSignedIn) {
    final onGate = path == ZinweRoutes.splash || path == ZinweRoutes.signIn;
    return onGate ? home : null;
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

  final router = GoRouter(
    initialLocation: ZinweRoutes.splash,
    refreshListenable: session,
    debugLogDiagnostics: debugLogDiagnostics,
    redirect: (context, state) => sessionRedirect(
      session: session.value,
      path: state.matchedLocation,
      home: home,
    ),
    routes: [
      GoRoute(path: ZinweRoutes.splash, builder: splashBuilder),
      GoRoute(path: ZinweRoutes.signIn, builder: signInBuilder),
      ...signedInRoutes,
    ],
  );
  ref.onDispose(() {
    router.dispose();
    session.dispose();
  });
  return router;
}
