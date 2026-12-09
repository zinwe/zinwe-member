import 'api_error.dart';

/// Why the server ended a session: the 401 `code` slugs of core §4.2 / §3.13.
///
/// Screens show one line per reason; [other] covers any slug a newer server
/// adds, so an unknown code still signs out cleanly.
enum SignOutReason {
  /// The person signed out on this phone (no server code).
  signedOut,

  /// `session_revoked`: signed out from Profile, another phone, or by the
  /// owner (core §4.4 rows 1–3, 7, 13).
  sessionRevoked,

  /// `session_expired`: not used for 60 days (core §4.2).
  sessionExpired,

  /// `app_access_off`: the owner switched the Zinwe app off for this member.
  appAccessOff,

  /// `member_inactive`: removed from the team, or the company's account is
  /// not active.
  memberInactive,

  /// Any other 401 (a bad token, a code this build does not know).
  other;

  /// Maps a server `code` (null = the person signed out themselves).
  static SignOutReason fromCode(String? code) => switch (code) {
    null || '' || 'signed_out' => signedOut,
    'session_revoked' => sessionRevoked,
    'session_expired' => sessionExpired,
    'app_access_off' => appAccessOff,
    'member_inactive' => memberInactive,
    _ => other,
  };
}

/// What a screen should do with an [ApiError] (contracts/core.md §3.13).
enum ApiProblem {
  /// No answer: offline, timeout, TLS. Keep what is shown, offer "Try again".
  offline,

  /// 401: the session is gone; the session controller signs out.
  signedOut,

  /// 403 `consent_required`: show the member notice step.
  consentRequired,

  /// 426: show "Update Zinwe".
  updateRequired,

  /// 429: wait [ThrottledError.retryAfter] before trying again.
  throttled,

  /// 404: the thing is gone or was never this member's.
  notFound,

  /// 409: the state moved on (`already_decided`, `ask_waiting`, …).
  conflict,

  /// 400 / 422: the input was refused; show `detail` next to the field.
  invalid,

  /// Any other 403 (`app_access_off` at sign-in, `files_need_pc`, …).
  forbidden,

  /// 5xx: the server failed; try again later.
  server,

  /// A 2xx with a body this build can't read.
  badAnswer,
}

/// Classifies an error for screens and state machines.
extension ApiErrorProblem on ApiError {
  ApiProblem get problem => switch (this) {
    NetworkError() => ApiProblem.offline,
    UnauthorizedError() => ApiProblem.signedOut,
    ConsentRequiredError() => ApiProblem.consentRequired,
    UpdateRequiredError() => ApiProblem.updateRequired,
    ThrottledError() => ApiProblem.throttled,
    ResponseFormatError() => ApiProblem.badAnswer,
    HttpStatusError(:final statusCode) => switch (statusCode) {
      404 || 410 => ApiProblem.notFound,
      409 => ApiProblem.conflict,
      400 || 422 => ApiProblem.invalid,
      403 => ApiProblem.forbidden,
      >= 500 => ApiProblem.server,
      _ => ApiProblem.invalid,
    },
  };

  /// The server's plain-English `detail`, or [fallback].
  String detailOr(String fallback) {
    final text = detail;
    return text == null || text.trim().isEmpty ? fallback : text;
  }

  /// DRF field errors (`{"version": ["…"]}`) for [field], first message.
  String? fieldError(String field) {
    final self = this;
    if (self is! HttpStatusError) return null;
    final body = self.body;
    if (body is! Map<String, Object?>) return null;
    final value = body[field];
    if (value is List<Object?> && value.isNotEmpty && value.first is String) {
      return value.first! as String;
    }
    return value is String ? value : null;
  }
}
