import 'package:flutter/foundation.dart';
import 'package:zinwe_api/zinwe_api.dart';

/// Whether someone is signed in. The token itself is never part of the state.
@immutable
sealed class SessionState {
  const SessionState();
}

/// A token is stored. It may still turn out to be dead: the first 401 moves
/// the session to [SessionSignedOut].
final class SessionSignedIn extends SessionState {
  const SessionSignedIn();

  @override
  bool operator ==(Object other) => other is SessionSignedIn;

  @override
  int get hashCode => (SessionSignedIn).hashCode;
}

/// No token. [reason] is the server's slug when the server ended the
/// session (e.g. `session_revoked`, `app_access_off`), null when the person
/// signed out or never signed in. [detail] is the server's own sentence,
/// when the 401 carried one.
final class SessionSignedOut extends SessionState {
  const SessionSignedOut({this.reason, this.detail});

  final String? reason;
  final String? detail;

  /// Why the server ended the session (core §3.13).
  SignOutReason get why => SignOutReason.fromCode(reason);

  /// The one line the sign-in screen shows after the server ended the
  /// session (core §3.13 4401: "sign out and show its code"). The server's
  /// [detail] wins; null when the person signed out themselves.
  String? get message {
    final text = detail?.trim();
    if (why == SignOutReason.signedOut) return null;
    if (text != null && text.isNotEmpty) return text;
    return switch (why) {
      SignOutReason.signedOut => null,
      SignOutReason.sessionRevoked =>
        'You were signed out of this phone. Sign in again to keep going.',
      SignOutReason.sessionExpired =>
        'You were signed out because Zinwe was not used on this phone for '
            '60 days.',
      SignOutReason.appAccessOff =>
        'Your company has turned the Zinwe app off for you. Ask your owner '
            'to turn it on.',
      SignOutReason.memberInactive =>
        'Your account is turned off. Ask your owner.',
      SignOutReason.other => 'You were signed out. Sign in again.',
    };
  }

  @override
  bool operator ==(Object other) =>
      other is SessionSignedOut &&
      other.reason == reason &&
      other.detail == detail;

  @override
  int get hashCode => Object.hash(SessionSignedOut, reason, detail);
}
