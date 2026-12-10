import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_core/zinwe_core.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

import '../data.dart';
import '../platform/outside.dart';
import '../routes.dart';

/// Profile, from the OK'd board Profile-view (Gate P, L58): the parts MB2
/// needs (who is signed in, signed-in phones, member notice, sign out).
/// Working hours, notifications, feedback and bug report come with their
/// milestones.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(memberMeProvider);
    final env = ref.watch(appEnvironmentProvider);
    final value = me.value;
    final notice = env.webPage(
      value?.consent.noticeUrl ?? '/legal/member-notice',
      fallback: '/legal/member-notice',
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(ZinweSpacing.x4),
        children: [
          if (value != null)
            _Header(me: value)
          else if (me.hasError)
            ZinweStateView(
              icon: Icons.cloud_off_outlined,
              title: "Couldn't load your profile",
              message: 'Check your internet and try again.',
              actionLabel: 'Try again',
              onAction: () => ref.invalidate(memberMeProvider),
            )
          else
            const Padding(
              padding: EdgeInsets.all(ZinweSpacing.x6),
              child: Center(child: CircularProgressIndicator()),
            ),
          const SizedBox(height: ZinweSpacing.x5),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ZinweChoiceRow(
                  card: false,
                  leading: const _RowIcon(Icons.smartphone_outlined),
                  title: 'Signed-in phones',
                  subtitle: value == null
                      ? null
                      : '${value.session.deviceName ?? 'This phone'} · '
                            'this phone',
                  onTap: () => context.push(AppRoutes.sessions),
                ),
                const Divider(indent: 16, endIndent: 16),
                ZinweChoiceRow(
                  card: false,
                  leading: const _RowIcon(Icons.description_outlined),
                  title: 'Member notice',
                  subtitle: 'What your company can see',
                  onTap: () =>
                      unawaited(ref.read(linkOpenerProvider).open(notice)),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZinweSpacing.x5),
          OutlinedButton.icon(
            onPressed: () => unawaited(showSignOutSheet(context)),
            icon: const Icon(Icons.logout),
            label: const Text('Sign out'),
          ),
          const SizedBox(height: ZinweSpacing.x4),
          Center(
            child: Text(
              '${env.displayName} ${env.appVersion}',
              style: ZinweType.mono.copyWith(color: ZinweColors.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.me});

  final MemberMe me;

  @override
  Widget build(BuildContext context) {
    final role = me.member.role;
    return Row(
      children: [
        CircleAvatar(
          radius: 36,
          backgroundColor: ZinweColors.accentTint,
          child: Text(
            initialsOf(me.member.name),
            style: ZinweType.heading.copyWith(color: ZinweColors.warn),
          ),
        ),
        const SizedBox(width: ZinweSpacing.x4),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(me.member.name, style: ZinweType.heading),
              Text(
                [
                  if (role != null && role.isNotEmpty) role,
                  me.company.name,
                ].join(' · '),
                style: ZinweType.body,
              ),
              if (me.member.email case final email?)
                Text(email, style: ZinweType.small),
            ],
          ),
        ),
      ],
    );
  }
}

class _RowIcon extends StatelessWidget {
  const _RowIcon(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: 20,
    backgroundColor: ZinweColors.surface2,
    child: Icon(icon, size: 20, color: ZinweColors.ink),
  );
}

/// The "Sign out?" sheet from the board Profile-signOut.
Future<void> showSignOutSheet(BuildContext context) => showModalBottomSheet(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(ZinweRadii.sheet)),
  ),
  builder: (_) => const SignOutSheet(),
);

class SignOutSheet extends ConsumerStatefulWidget {
  const SignOutSheet({super.key});

  @override
  ConsumerState<SignOutSheet> createState() => _SignOutSheetState();
}

class _SignOutSheetState extends ConsumerState<SignOutSheet> {
  bool _busy = false;
  String? _error;

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (mounted) Navigator.of(context).pop();
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.problem == ApiProblem.offline
            ? 'No connection. "Everywhere" needs the internet; this phone '
                  'can still sign out.'
            : e.detailOr('Something went wrong. Try again.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.read(sessionControllerProvider.notifier);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          ZinweSpacing.x6,
          0,
          ZinweSpacing.x6,
          ZinweSpacing.x6,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text('Sign out?', style: ZinweType.heading),
                ),
                IconButton.filledTonal(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: ZinweSpacing.x3),
            const Text(
              'Your chats, tasks and notes stay safe. Sign in again with your '
              'work email.',
              style: ZinweType.body,
            ),
            const SizedBox(height: ZinweSpacing.x5),
            ZinwePrimaryButton(
              label: 'Sign out of this phone',
              loading: _busy,
              onPressed: () => unawaited(_run(session.signOut)),
            ),
            const SizedBox(height: ZinweSpacing.x3),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: ZinweColors.danger,
                side: const BorderSide(color: ZinweColors.dangerTint, width: 2),
              ),
              onPressed: _busy
                  ? null
                  : () => unawaited(_run(session.signOutEverywhere)),
              child: const Text('Sign out everywhere'),
            ),
            if (_error != null) ...[
              const SizedBox(height: ZinweSpacing.x3),
              Text(
                _error!,
                style: ZinweType.small.copyWith(color: ZinweColors.danger),
              ),
            ],
            const SizedBox(height: ZinweSpacing.x4),
            const Text(
              '“Everywhere” signs out every phone and browser. Your PC stays '
              'linked.',
              style: ZinweType.small,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
