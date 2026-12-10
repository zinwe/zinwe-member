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

/// How long a cold start waits on splash for the first notice check before
/// it opens the app anyway (the server still enforces the notice).
const Duration consentCheckWait = Duration(seconds: 5);

/// [consentCheckWait], swapped in tests.
final consentCheckWaitProvider = Provider<Duration>((ref) => consentCheckWait);

/// Whether this member session must accept the member notice before the
/// app opens (core §4.5).
@immutable
final class ConsentGateState {
  const ConsentGateState({
    this.needed = false,
    this.consent,
    this.busy = false,
    this.error,
    this.checked = true,
  });

  final bool needed;

  /// False from opening the app signed in until the first `me` check
  /// answers, fails or [consentCheckWait] passes: the router holds the
  /// splash screen and the live channel waits, so home never flashes before
  /// the notice. Always true in the business app.
  final bool checked;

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
    bool? checked,
  }) => ConsentGateState(
    needed: needed ?? this.needed,
    consent: consent ?? this.consent,
    busy: busy ?? this.busy,
    error: clearError ? null : (error ?? this.error),
    checked: checked ?? this.checked,
  );
}

final consentGateProvider = NotifierProvider<ConsentGate, ConsentGateState>(
  ConsentGate.new,
);

/// Turns the notice step on from three places: the sign-in answer, any
/// call answering 403 `consent_required`, and a check of `me` when the app
/// opens signed in. Member app only.
class ConsentGate extends Notifier<ConsentGateState> {
  Timer? _wait;
  Future<void>? _afterRefusal;

  @override
  ConsentGateState build() {
    if (ref.watch(appEnvironmentProvider).kind != AppKind.member) {
      return const ConsentGateState();
    }
    final http = ref.watch(zinweHttpProvider);
    final sub = http.consentRequired.listen((_) => unawaited(require()));
    ref.onDispose(() {
      unawaited(sub.cancel());
      _wait?.cancel();
    });
    ref.listen<AsyncValue<SessionState>>(sessionControllerProvider, (
      previous,
      next,
    ) {
      final was = previous?.value;
      final now = next.value;
      if (now is SessionSignedOut) {
        _wait?.cancel();
        state = const ConsentGateState(checked: false);
      } else if (now is SessionSignedIn && was == null) {
        // Opened signed in: ask once whether the notice changed, holding
        // the app on splash until the answer (or [consentCheckWait]).
        _wait?.cancel();
        _wait = Timer(ref.read(consentCheckWaitProvider), _checkedNow);
        unawaited(_check());
      }
    }, fireImmediately: true);
    // Unchecked until the sign-in answer or the opening `me` check says.
    return const ConsentGateState(checked: false);
  }

  void _checkedNow() {
    _wait?.cancel();
    if (ref.mounted && !state.checked) state = state.copyWith(checked: true);
  }

  /// From the sign-in answer (`SignedIn.consent`).
  void fromSignIn(Consent consent) {
    _wait?.cancel();
    state = ConsentGateState(needed: consent.needsAcceptance, consent: consent);
  }

  /// A call answered 403 `consent_required` (or the live channel closed
  /// 4401 `consent_required`): show the notice, and read the version the
  /// server wants now from `me` (open while consent is pending). Always
  /// asked again: the version held from sign-in or the opening check is the
  /// one the member already accepted, so "I agree" must not send it.
  /// Refusals that arrive together share one `me` call.
  Future<void> require() {
    if (!state.needed) state = state.copyWith(needed: true);
    return _afterRefusal ??= _check().whenComplete(() => _afterRefusal = null);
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
    } finally {
      if (ref.mounted) _checkedNow();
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
