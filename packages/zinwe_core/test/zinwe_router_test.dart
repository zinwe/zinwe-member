import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:zinwe_core/zinwe_core.dart';

import 'support/harness.dart';

void main() {
  group('sessionRedirect', () {
    const loading = AsyncLoading<SessionState>();
    const signedIn = AsyncData<SessionState>(SessionSignedIn());
    const signedOut = AsyncData<SessionState>(SessionSignedOut());
    final failed = AsyncError<SessionState>(
      Exception('keystore'),
      StackTrace.empty,
    );

    test('loading waits on the splash', () {
      expect(sessionRedirect(session: loading, path: '/chat'), '/splash');
      expect(sessionRedirect(session: loading, path: '/splash'), isNull);
    });

    test('signed out goes to sign-in', () {
      expect(sessionRedirect(session: signedOut, path: '/'), '/sign-in');
      expect(sessionRedirect(session: signedOut, path: '/splash'), '/sign-in');
      expect(sessionRedirect(session: signedOut, path: '/sign-in'), isNull);
    });

    test('an unreadable session is treated as signed out', () {
      expect(sessionRedirect(session: failed, path: '/'), '/sign-in');
    });

    test('signed in leaves the gate and stays elsewhere', () {
      expect(sessionRedirect(session: signedIn, path: '/sign-in'), '/');
      expect(sessionRedirect(session: signedIn, path: '/splash'), '/');
      expect(sessionRedirect(session: signedIn, path: '/chat'), isNull);
      expect(
        sessionRedirect(session: signedIn, path: '/splash', home: '/today'),
        '/today',
      );
    });
  });

  group('createZinweRouter', () {
    final routerProvider = Provider<GoRouter>(
      (ref) => createZinweRouter(
        ref,
        splashBuilder: (_, _) => const Text('splash'),
        signInBuilder: (_, _) => const Text('sign in'),
        signedInRoutes: [
          GoRoute(path: '/', builder: (_, _) => const Text('home')),
        ],
      ),
    );

    Future<ProviderContainer> pumpApp(
      WidgetTester tester,
      MemoryTokenStore tokens,
    ) async {
      final container = makeContainer(tokens: tokens);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: Consumer(
            builder: (context, ref, _) => WidgetsApp.router(
              color: const Color(0xFF141210),
              routerConfig: ref.watch(routerProvider),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return container;
    }

    testWidgets('signed out lands on sign-in', (tester) async {
      await pumpApp(tester, MemoryTokenStore());
      expect(find.text('sign in'), findsOneWidget);
    });

    testWidgets('signed in lands on home, sign-out returns to sign-in', (
      tester,
    ) async {
      final container = await pumpApp(tester, MemoryTokenStore('zm_1'));
      expect(find.text('home'), findsOneWidget);

      await tester.runAsync(
        () => container.read(sessionControllerProvider.notifier).signOut(),
      );
      await tester.pumpAndSettle();
      expect(find.text('sign in'), findsOneWidget);
    });
  });
}
