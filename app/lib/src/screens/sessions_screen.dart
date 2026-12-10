import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_core/zinwe_core.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

import '../data.dart';
import 'profile_screen.dart';

/// "Signed-in phones" from the Profile row. Device name and last used only
/// (DECISIONS L42). Signing out another phone is one tap; this phone signs
/// out through the board's sign-out sheet.
class SessionsScreen extends ConsumerWidget {
  const SessionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(memberSessionsProvider);
    final now = ref.watch(clockProvider)();
    return Scaffold(
      appBar: AppBar(title: const Text('Signed-in phones')),
      body: switch (sessions) {
        AsyncData(:final value) => RefreshIndicator(
          onRefresh: () => ref.refresh(memberSessionsProvider.future),
          child: ListView(
            padding: const EdgeInsets.all(ZinweSpacing.x4),
            children: [
              for (final s in value) ...[
                _SessionRow(session: s, now: now),
                const SizedBox(height: ZinweSpacing.x2),
              ],
              const SizedBox(height: ZinweSpacing.x4),
              OutlinedButton(
                onPressed: () => unawaited(showSignOutSheet(context)),
                child: const Text('Sign out…'),
              ),
              const SizedBox(height: ZinweSpacing.x3),
              const Text(
                'Lost a phone? Sign it out here. Your PC stays linked.',
                style: ZinweType.small,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        AsyncError() => ZinweStateView(
          icon: Icons.cloud_off_outlined,
          title: "Couldn't load your phones",
          message: 'Check your internet and try again.',
          actionLabel: 'Try again',
          onAction: () => ref.invalidate(memberSessionsProvider),
        ),
        _ => const ZinweLoadingState(),
      },
    );
  }
}

class _SessionRow extends ConsumerStatefulWidget {
  const _SessionRow({required this.session, required this.now});

  final MemberSession session;
  final DateTime now;

  @override
  ConsumerState<_SessionRow> createState() => _SessionRowState();
}

class _SessionRowState extends ConsumerState<_SessionRow> {
  bool _busy = false;

  Future<void> _revoke() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(memberSessionsApiProvider).revoke(widget.session.id);
      ref.invalidate(memberSessionsProvider);
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            e.problem == ApiProblem.offline
                ? 'No connection. Try again.'
                : e.detailOr('Could not sign that phone out. Try again.'),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final name = s.deviceName ?? (s.platform == 'web' ? 'Browser' : 'Phone');
    final used = s.current
        ? 'This phone'
        : 'Last used ${lastUsedLabel(s.lastUsedAt, widget.now).toLowerCase()}';
    return ZinweChoiceRow(
      showInitials: false,
      leading: Icon(
        s.platform == 'web' ? Icons.laptop_outlined : Icons.smartphone_outlined,
        color: ZinweColors.ink2,
      ),
      title: name,
      subtitle: used,
      onTap: null,
      trailing: s.current
          ? const SizedBox.shrink()
          : TextButton(
              onPressed: _busy ? null : () => unawaited(_revoke()),
              child: const Text('Sign out'),
            ),
    );
  }
}
