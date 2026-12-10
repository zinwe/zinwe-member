import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_core/zinwe_core.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

import '../platform/outside.dart';
import 'brand_header.dart';

/// The member notice step (core §4.5, LEGAL-06). Not drawn on a board: the
/// lead default in specs/v20.md §1.2 (one screen, the notice, "I agree" and
/// "Not now (sign out)").
class ConsentScreen extends ConsumerWidget {
  const ConsentScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gate = ref.watch(consentGateProvider);
    final env = ref.watch(appEnvironmentProvider);
    final notice = env.webPage(
      gate.consent?.noticeUrl ?? '/legal/member-notice',
      fallback: '/legal/member-notice',
    );
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.symmetric(
              horizontal: ZinweSpacing.x6,
              vertical: ZinweSpacing.x8,
            ),
            children: [
              const BrandHeader(),
              const SizedBox(height: ZinweSpacing.x8),
              const Text('Before you start', style: ZinweType.phoneTitle),
              const SizedBox(height: ZinweSpacing.x2),
              const Text(
                'Your company uses Zinwe for tasks, team chat and work time '
                'on your work PC. The member notice says what your company '
                'can and cannot see.',
                style: ZinweType.body,
              ),
              const SizedBox(height: ZinweSpacing.x4),
              Card(
                child: ZinweChoiceRow(
                  card: false,
                  showInitials: false,
                  leading: const Icon(
                    Icons.description_outlined,
                    color: ZinweColors.ink2,
                  ),
                  title: 'Zinwe member notice',
                  subtitle: 'Version ${gate.version}',
                  trailing: const Icon(
                    Icons.open_in_new,
                    size: 18,
                    color: ZinweColors.muted,
                  ),
                  onTap: () =>
                      unawaited(ref.read(linkOpenerProvider).open(notice)),
                ),
              ),
              if (gate.error != null) ...[
                const SizedBox(height: ZinweSpacing.x3),
                Text(
                  gate.error!,
                  style: ZinweType.small.copyWith(color: ZinweColors.danger),
                ),
              ],
              const SizedBox(height: ZinweSpacing.x6),
              ZinwePrimaryButton(
                label: 'I agree',
                loading: gate.busy,
                onPressed: () =>
                    unawaited(ref.read(consentGateProvider.notifier).accept()),
              ),
              const SizedBox(height: ZinweSpacing.x3),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: gate.busy
                      ? null
                      : () => unawaited(
                          ref
                              .read(sessionControllerProvider.notifier)
                              .signOut(),
                        ),
                  child: const Text('Not now (sign out)'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
