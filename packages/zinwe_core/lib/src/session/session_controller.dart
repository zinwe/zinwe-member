import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zinwe_api/zinwe_api.dart';

import '../device/device_identity.dart';
import '../files/drive_uploads.dart';
import '../files/file_providers.dart';
import '../providers.dart';
import '../push/push_guard.dart';
import 'session_state.dart';

/// The session for the whole app. Loading while the token is read from
/// secure storage, then signed in or signed out.
final sessionControllerProvider =
    AsyncNotifierProvider<SessionController, SessionState>(
      SessionController.new,
    );

/// How long sign-out waits for each Keystore step (the push clean-up
/// marker, the token, the upload jobs): a Keystore that hangs never holds
/// a sign-out (L84 (5)).
const cleanupMarkTimeout = Duration(seconds: 3);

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
  ///
  /// When the server part fails for a reason other than a dead token, the
  /// old token is kept (Keystore) with a clean-up marker, and push sends it
  /// again on each start and resume until it goes through (a1c #14): else
  /// the phone keeps getting the old account's pushes.
  Future<void> signOut() async {
    _signingOut = true;
    String? leftOver;
    try {
      await ref.read(serverSignOutProvider)();
    } on UnauthorizedError {
      // Already revoked or too old: nothing left on the server.
    } on ApiError {
      // Offline or a server error: the phone still signs out, and the
      // server part is tried again later.
      leftOver = await _readToken();
    } finally {
      _signingOut = false;
    }
    await _endLocally(null, null, leftOver);
  }

  Future<String?> _readToken() async {
    try {
      return await ref.read(tokenStoreProvider).read();
    } on Object {
      return null;
    }
  }

  void _onServerSignedOut(SignedOutSignal signal) {
    if (_signingOut) return;
    // A 401 with no code still ended the session on the server's side.
    unawaited(
      _endLocally(signal.code ?? 'signed_out_by_server', signal.detail),
    );
  }

  Future<void> _endLocally(
    String? reason, [
    String? detail,
    String? serverLeftOver,
  ]) async {
    if (state.value is SessionSignedOut) return;
    try {
      // Push forgets this phone's FCM token (and, with [serverLeftOver],
      // sends the sign-out again) even if the app dies right after this.
      // A Keystore that hangs must not hold the sign-out: 3 s, then the
      // phone signs out without the marker (L84 (5)).
      await PushCleanup(
        ref.read(keyValueStoreProvider),
        ref.read(appEnvironmentProvider).kind,
      ).mark(token: serverLeftOver).timeout(cleanupMarkTimeout);
    } on Object {
      // Storage blocked or too slow: push still forgets the token in this
      // run.
    }
    try {
      await ref.read(tokenStoreProvider).clear().timeout(cleanupMarkTimeout);
    } on Object {
      // Storage blocked or too slow: the phone still treats the session as
      // ended now; the clear keeps going in the background.
    }
    try {
      // Uploads waiting for Drive (their session URLs and words) go even
      // if no chat or task screen made the upload queue in this run.
      await ref
          .read(keyValueStoreProvider)
          .delete(driveUploadsKey(ref.read(appEnvironmentProvider).kind))
          .timeout(cleanupMarkTimeout);
    } on Object {
      // Storage blocked or too slow: the queue's own sign-out listener and
      // the 24 h sweep still clear them.
    }
    // Their cached copies, opened files and picker copies: deleted in the
    // background, so a slow disk never holds the sign-out.
    unawaited(wipeFileCache(ref.read(fileCacheDirProvider)));
    if (!ref.mounted) return;
    state = AsyncData(SessionSignedOut(reason: reason, detail: detail));
  }
}
