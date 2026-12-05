import 'package:flutter/foundation.dart';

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
/// signed out or never signed in.
final class SessionSignedOut extends SessionState {
  const SessionSignedOut({this.reason});

  final String? reason;

  @override
  bool operator ==(Object other) =>
      other is SessionSignedOut && other.reason == reason;

  @override
  int get hashCode => Object.hash(SessionSignedOut, reason);
}
