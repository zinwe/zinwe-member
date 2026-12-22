import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zinwe_api/zinwe_api.dart';

import '../providers.dart';

/// What the version check said (core §6).
@immutable
final class VersionGateState {
  const VersionGateState({
    this.required = false,
    this.suggested = false,
    this.minVersion,
    this.latestVersion,
    this.storeUrl,
    this.message,
    this.chatClientRefDedupe = false,
  });

  /// This version may no longer be used: only the update screen shows.
  final bool required;

  /// A newer version exists; the app keeps working.
  final bool suggested;
  final String? minVersion;
  final String? latestVersion;
  final String? storeUrl;
  final String? message;

  /// The server said it de-duplicates chat line `client_ref`s (core C49,
  /// L78(1)). Off until a version check answered with it.
  final bool chatClientRefDedupe;
}

final versionGateProvider = NotifierProvider<VersionGate, VersionGateState>(
  VersionGate.new,
);

/// MB7: `GET /api/app/version/` once when the app opens, and any 426 from
/// any call (or the live channel's close 4426) moves the app to the update
/// screen.
class VersionGate extends Notifier<VersionGateState> {
  @override
  VersionGateState build() {
    final http = ref.watch(zinweHttpProvider);
    final sub = http.updateRequired.listen(_required);
    ref.onDispose(sub.cancel);
    return const VersionGateState();
  }

  void _required(UpdateRequiredError e) {
    state = VersionGateState(
      required: true,
      minVersion: e.minVersion ?? state.minVersion,
      latestVersion: e.latestVersion ?? state.latestVersion,
      storeUrl: e.storeUrl ?? state.storeUrl,
      message: e.detail ?? state.message,
      chatClientRefDedupe: state.chatClientRefDedupe,
    );
  }

  /// Asks the server whether this version is still allowed. Offline or a
  /// strange answer: nothing changes (the next 426 still gets through).
  Future<void> check() async {
    final identity = ref.read(appEnvironmentProvider).identity;
    try {
      final info = await ref.read(appVersionApiProvider).check(identity);
      if (!ref.mounted || state.required) return;
      state = VersionGateState(
        required: info.update == UpdateAdvice.required,
        suggested: info.update == UpdateAdvice.suggested,
        minVersion: info.minVersion,
        latestVersion: info.latestVersion,
        storeUrl: info.storeUrl,
        message: info.message,
        chatClientRefDedupe: info.chatClientRefDedupe,
      );
    } on ApiError {
      // keep the current state
    }
  }
}
