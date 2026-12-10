import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

import '../routes.dart';

/// Placeholder for the signed-in home. "Today" comes with its milestone;
/// Profile (sign out, signed-in phones) is reachable from here.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: 'Profile',
            onPressed: () => context.push(AppRoutes.profile),
            icon: const Icon(Icons.account_circle_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: ZinweEmptyState(
          icon: Icons.check_circle_outline,
          title: "You're signed in",
          message: 'Your tasks and chats will show up here.',
          actionLabel: 'Profile',
          onAction: () => context.push(AppRoutes.profile),
        ),
      ),
    );
  }
}
