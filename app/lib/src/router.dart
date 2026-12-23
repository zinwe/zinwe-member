import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:zinwe_core/zinwe_core.dart';

import 'routes.dart';
import 'screens/chat_pages.dart';
import 'screens/consent_screen.dart';
import 'screens/home_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/sessions_screen.dart';
import 'screens/sign_in_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/update_screen.dart';

/// The member app's routes on top of the shared session, notice and update
/// gates.
final appRouterProvider = Provider<GoRouter>(
  (ref) => createZinweRouter(
    ref,
    splashBuilder: (_, _) => const SplashScreen(),
    signInBuilder: (_, _) => const SignInScreen(),
    consentBuilder: (_, _) => const ConsentScreen(),
    updateBuilder: (_, _) => const UpdateScreen(),
    signedInRoutes: [
      GoRoute(
        path: ZinweRoutes.home,
        builder: (_, _) => const HomeScreen(),
        routes: [
          GoRoute(
            path: AppRoutes.chats.substring(1),
            builder: (_, _) => const ChatsPage(),
            routes: [
              GoRoute(
                path: ':key',
                builder: (_, state) =>
                    ChatThreadPage(chatKey: state.pathParameters['key']!),
              ),
            ],
          ),
          GoRoute(
            path: AppRoutes.tasks.substring(1),
            builder: (_, _) => const TasksPage(),
            routes: [
              GoRoute(path: 'day', builder: (_, _) => const DayBoardPage()),
              GoRoute(
                path: ':id',
                builder: (_, state) => TaskOpenPage(
                  taskId: int.tryParse(state.pathParameters['id']!) ?? 0,
                ),
              ),
            ],
          ),
          GoRoute(
            path: AppRoutes.profile.substring(1),
            builder: (_, _) => const ProfileScreen(),
            routes: [
              GoRoute(
                path: 'phones',
                builder: (_, _) => const SessionsScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  ),
);
