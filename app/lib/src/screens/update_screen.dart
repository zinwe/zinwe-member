import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_core/zinwe_core.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

import '../platform/outside.dart';

/// MB7 "Update Zinwe" after a 426 (core §6). Not drawn on a board: the lead
/// default in specs/v20.md §1.2 (full screen, "Update Zinwe", store
/// button).
class UpdateScreen extends ConsumerStatefulWidget {
  const UpdateScreen({super.key});

  @override
  ConsumerState<UpdateScreen> createState() => _UpdateScreenState();
}

class _UpdateScreenState extends ConsumerState<UpdateScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _update() async {
    final gate = ref.read(versionGateProvider);
    setState(() {
      _busy = true;
      _error = null;
    });
    UpdateOutcome outcome;
    try {
      outcome = await ref
          .read(appUpdaterProvider)
          .update(
            // Only an https Play link from the server; else our own page.
            storeUrl: safeStoreUrl(gate.storeUrl, fallback: memberAppStoreUrl),
          );
    } on Object {
      outcome = UpdateOutcome.failed;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = outcome == UpdateOutcome.failed
          ? 'Could not open the Play Store. Open it and update Zinwe there.'
          : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final gate = ref.watch(versionGateProvider);
    final env = ref.watch(appEnvironmentProvider);
    final message = gate.message;
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: ZinweStateView(
            icon: Icons.system_update_outlined,
            iconColor: ZinweColors.warn,
            iconBackground: ZinweColors.accentTint,
            title: 'Update Zinwe',
            message: message != null && message.isNotEmpty
                ? message
                : 'This version (${env.appVersion}) no longer works. Update '
                      'to keep your chats and tasks coming.',
          ),
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.all(ZinweSpacing.x6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_error != null) ...[
                Text(
                  _error!,
                  style: ZinweType.small.copyWith(color: ZinweColors.danger),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: ZinweSpacing.x3),
              ],
              ZinwePrimaryButton(
                label: 'Update Zinwe',
                loading: _busy,
                onPressed: () => unawaited(_update()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
