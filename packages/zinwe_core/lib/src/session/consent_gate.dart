import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zinwe_api/zinwe_api.dart';

import '../env/app_kind.dart';
import '../providers.dart';
import 'session_controller.dart';
import 'session_state.dart';

/// The member notice version the app was built against (DECISIONS L49).
/// The server's `current_version` wins when it sends one.
const String memberNoticeVersion = '2026-10-22';

/// Whether this member session must accept the member notice before the
/// app opens (core §4.5).
@immutable
final class ConsentGateState {
  const ConsentGateState({
    this.needed = false,
    this.consent,
    this.busy = false,
    this.error,
  });

  final bool needed;

  /// The server's consent answer, when known (notice URL, version).
  final Consent? consent;
  final bool busy;
  final String? error;

  /// The version "I agree" sends.
  String get version => consent?.currentVersion ?? memberNoticeVersion;

  ConsentGateState copyWith({
    bool? needed,
    Consent? consent,
    bool? busy,
    String? error,
    bool clearError = false,
  }) => ConsentGateState(
    needed: needed ?? this.needed,
    consent: consent ?? this.consent,
    busy: busy ?? this.busy,
    error: clearError ? null : (error ?? this.error),
  );
}

final consentGateProvider = NotifierProvider<ConsentGate, ConsentGateState>(
  ConsentGate.new,
);

/// Turns the notice step on from three places: the sign-in answer, any
/// call answering 403 `consent_required`, and a check of `me` when the app
/// opens signed in. Member app only.
class ConsentGate extends Notifier<ConsentGateState> {
  @override
  ConsentGateState build() {
    if (ref.watch(appEnvironmentProvider).kind != AppKind.member) {
      return const ConsentGateState();
    }
    final http = ref.watch(zinweHttpProvider);
    final sub = http.consentRequired.listen((_) => unawaited(require()));
    ref.onDispose(sub.cancel);
    ref.listen<AsyncValue<SessionState>>(sessionControllerProvider, (
      previous,
      next,
    ) {
      final was = previous?.value;
      final now = next.value;
      if (now is SessionSignedOut) {
        state = const ConsentGateState();
      } else if (now is SessionSignedIn && was == null) {
        // Opened signed in: ask once whether the notice changed.
        unawaited(_check());
      }
    }, fireImmediately: true);
    return const ConsentGateState();
  }

  /// From the sign-in answer (`SignedIn.consent`).
  void fromSignIn(Consent consent) {
    state = ConsentGateState(needed: consent.needsAcceptance, consent: consent);
  }

  /// A call answered 403 `consent_required`: show the notice, and read the
  /// current version from `me` (open while consent is pending).
  Future<void> require() async {
    if (!state.needed) state = state.copyWith(needed: true);
    if (state.consent?.currentVersion == null) await _check();
  }

  Future<void> _check() async {
    try {
      final me = await ref.read(memberSessionsApiProvider).me();
      if (!ref.mounted) return;
      state = state.copyWith(
        needed: state.needed || me.consent.needsAcceptance,
        consent: me.consent,
      );
    } on ApiError {
      // Offline or signed out: the next gated call asks again.
    }
  }

  /// "I agree". True when accepted; on failure [ConsentGateState.error]
  /// says why in plain words.
  Future<bool> accept() async {
    if (state.busy) return false;
    state = state.copyWith(busy: true, clearError: true);
    try {
      final consent = await ref
          .read(memberAuthApiProvider)
          .acceptConsent(state.version);
      if (!ref.mounted) return false;
      state = ConsentGateState(consent: consent);
      return true;
    } on ApiError catch (e) {
      if (!ref.mounted) return false;
      final versionError = e.fieldError('version');
      state = state.copyWith(
        busy: false,
        error:
            versionError ??
            switch (e.problem) {
              ApiProblem.offline =>
                'No connection. Check your internet and try again.',
              _ => e.detailOr('Something went wrong. Try again in a minute.'),
            },
      );
      // The notice may have changed under us: read the new version.
      if (versionError != null) await _check();
      return false;
    }
  }
}
