/// Every failure the Zinwe API client throws. Callers switch on the subtype.
///
/// REST error bodies are `{"code": "<slug>", "detail": "<plain English>"}`
/// (contracts/core.md §3.13); [code] and [detail] carry them when present.
sealed class ApiError implements Exception {
  const ApiError({this.code, this.detail});

  /// The backend's error slug, e.g. `invalid_code`, if it sent one.
  final String? code;

  /// The backend's plain-English message, if it sent one.
  final String? detail;
}

/// 426: this app version is too old (core §6). Show the update screen.
final class UpdateRequiredError extends ApiError {
  const UpdateRequiredError({
    super.code,
    super.detail,
    this.minVersion,
    this.latestVersion,
    this.storeUrl,
  });

  final String? minVersion;
  final String? latestVersion;
  final String? storeUrl;

  @override
  String toString() => 'UpdateRequiredError(min: $minVersion)';
}

/// 401: the token is missing, revoked or expired (core §4.2). The session ends.
final class UnauthorizedError extends ApiError {
  const UnauthorizedError({super.code, super.detail});

  @override
  String toString() => 'UnauthorizedError($code)';
}

/// 403 `consent_required` (core §4.5): this member session has not accepted
/// the current member notice. Every member route but sign-out, `me`, the
/// sessions list and `consent` answers this until `POST /api/member/consent/`.
final class ConsentRequiredError extends ApiError {
  const ConsentRequiredError({super.code, super.detail});

  @override
  String toString() => 'ConsentRequiredError()';
}

/// 429: too many tries. [retryAfter] says when to try again, if known.
final class ThrottledError extends ApiError {
  const ThrottledError({super.code, super.detail, this.retryAfter});

  final Duration? retryAfter;

  @override
  String toString() => 'ThrottledError(retryAfter: $retryAfter)';
}

/// Any other non-2xx answer (400, 403, 404, 409, 5xx …).
final class HttpStatusError extends ApiError {
  const HttpStatusError({
    required this.statusCode,
    super.code,
    super.detail,
    this.body,
    this.retryAfter,
  });

  final int statusCode;

  /// The decoded body, e.g. DRF field errors `{"version": ["…"]}`.
  final Object? body;

  /// The `Retry-After` header (a 503 "ask later", core C43), if any.
  final Duration? retryAfter;

  @override
  String toString() => 'HttpStatusError($statusCode, $code)';
}

/// What kind of transport failure happened.
enum NetworkFailure { timeout, offline, cancelled, badCertificate, unknown }

/// No usable answer arrived: offline, timeout, TLS problem.
final class NetworkError extends ApiError {
  const NetworkError(this.failure, {this.cause, this.beforeSend = false});

  final NetworkFailure failure;
  final Object? cause;

  /// True only when the request surely never left the phone: the
  /// connection itself failed (DNS, refused, no route) before any byte of
  /// the request went out. A connection that dropped after the request was
  /// written (`offline` too, in Dio's words) is false: it may have landed.
  final bool beforeSend;

  @override
  String toString() => 'NetworkError($failure)';
}

/// The server answered 2xx but the body was not the shape we expect.
final class ResponseFormatError extends ApiError {
  const ResponseFormatError(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => 'ResponseFormatError($message)';
}
