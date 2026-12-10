import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zinwe_api/zinwe_api.dart';

import '../providers.dart';
import 'session_state.dart';

/// The session for the whole app. Loading while the token is read from
/// secure storage, then signed in or signed out.
final sessionControllerProvider =
    AsyncNotifierProvider<SessionController, SessionState>(
      SessionController.new,
    );

class SessionController extends AsyncNotifier<SessionState> {
  bool _signingOut = false;

  @override
  Future<SessionState> build() async {
    final http = ref.watch(zinweHttpProvider);
    final subscription = http.signedOut.listen(_onServerSignedOut);
    ref.onDispose(subscription.cancel);

    final token = await ref.watch(tokenStoreProvider).read();
    return token == null || token.isEmpty
        ? const SessionSignedOut()
        : const SessionSignedIn();
  }

  /// Stores a fresh token from a successful sign-in.
  Future<void> signIn(String token) async {
    await ref.read(tokenStoreProvider).write(token);
    if (!ref.mounted) return;
    state = const AsyncData(SessionSignedIn());
  }

  /// The server ended the session another way than a 401 on a call (the
  /// live channel's ticket answered with a session code). [code] is the
  /// server's slug, e.g. `session_revoked`.
  Future<void> serverEnded(String? code) async {
    if (state.value is SessionSignedOut) return;
    await _endLocally(code);
  }

  /// "Sign out everywhere" (member app): ends every phone and browser
  /// session on the server, then this phone. The member's PC stays linked.
  /// Offline or a server error: nothing changes here and the error is
  /// thrown, so the screen can say so. A dead token signs out anyway.
  Future<void> signOutEverywhere() async {
    _signingOut = true;
    try {
      await ref.read(memberSessionsApiProvider).signOutAll();
    } on UnauthorizedError {
      // Already gone on the server.
    } finally {
      _signingOut = false;
    }
    await _endLocally(null);
  }

  /// Signs out on the server (best effort) and on this phone (always).
  /// Signing out must work offline and with a dead token (core §4.5, X-14).
  Future<void> signOut() async {
    _signingOut = true;
    try {
      await ref.read(serverSignOutProvider)();
    } on ApiError {
      // Offline, already revoked or too old: the phone still signs out.
    } finally {
      _signingOut = false;
    }
    await _endLocally(null);
  }

  void _onServerSignedOut(SignedOutSignal signal) {
    if (_signingOut) return;
    // A 401 with no code still ended the session on the server's side.
    unawaited(
      _endLocally(signal.code ?? 'signed_out_by_server', signal.detail),
    );
  }

  Future<void> _endLocally(String? reason, [String? detail]) async {
    if (state.value is SessionSignedOut) return;
    try {
      await ref.read(tokenStoreProvider).clear();
    } on Object {
      // Storage blocked: the phone still treats the session as ended.
    }
    if (!ref.mounted) return;
    state = AsyncData(SessionSignedOut(reason: reason, detail: detail));
  }
}
