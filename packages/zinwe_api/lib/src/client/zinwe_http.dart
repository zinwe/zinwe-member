import 'dart:async';
import 'dart:math';

import 'package:dio/dio.dart';

import 'api_error.dart';
import 'app_identity.dart';
import 'connect_phase.dart';
import 'interceptors.dart';
import 'retry_policy.dart';

/// Why the session ended on the server side (a 401 on a request that carried
/// a token). [code] is the core §4.2 slug, e.g. `session_revoked`.
final class SignedOutSignal {
  const SignedOutSignal({this.code, this.detail});

  final String? code;
  final String? detail;
}

/// Cancels one request (e.g. a 25 s long-poll when the app goes to the
/// background). A cancelled request throws `NetworkError(cancelled)`.
final class RequestCancel {
  final CancelToken _token = CancelToken();

  bool get isCancelled => _token.isCancelled;

  void cancel() {
    if (!_token.isCancelled) _token.cancel();
  }
}

/// A decoded answer: status plus JSON body (null for 204).
final class ApiResponse {
  const ApiResponse(this.statusCode, this.data);

  final int statusCode;
  final Object? data;
}

/// The one HTTP client both apps use. It owns a [Dio] with the Zinwe
/// interceptors, turns every failure into an [ApiError], and publishes the
/// two app-wide signals:
///
/// * [signedOut]: a request that carried a token got 401, so the token is
///   dead (revoked, expired, app access off) and the app must sign out.
/// * [updateRequired]: any request got 426 (core §6).
/// * [consentRequired]: a request that carried a token got 403
///   `consent_required` (core §4.5): show the member notice step.
///
/// Nothing here logs: no `LogInterceptor`, no `print`. Tokens and bodies
/// never reach a log (README "Security notes").
///
/// Endpoint classes (e.g. `MemberAuthApi`) sit on top and parse models.
final class ZinweHttp {
  ZinweHttp({
    required Uri baseUrl,
    required AppIdentity identity,
    required AuthScheme scheme,
    required TokenReader readToken,
    RetryPolicy retryPolicy = const RetryPolicy(),
    Duration connectTimeout = const Duration(seconds: 10),
    Duration receiveTimeout = const Duration(seconds: 20),
    HttpClientAdapter? adapter,
    Sleep? sleep,
    Random? random,
  }) : _dio = Dio(
         BaseOptions(
           baseUrl: baseUrl.toString(),
           connectTimeout: connectTimeout,
           receiveTimeout: receiveTimeout,
           contentType: Headers.jsonContentType,
           headers: const {'Accept': 'application/json'},
         ),
       ) {
    if (adapter != null) _dio.httpClientAdapter = adapter;
    _dio.interceptors.addAll([
      AppHeaderInterceptor(identity),
      AuthInterceptor(scheme: scheme, readToken: readToken),
      RetryInterceptor(
        dio: _dio,
        policy: retryPolicy,
        sleep: sleep,
        random: random,
      ),
    ]);
  }

  final Dio _dio;
  final StreamController<SignedOutSignal> _signedOut =
      StreamController<SignedOutSignal>.broadcast();
  final StreamController<UpdateRequiredError> _updateRequired =
      StreamController<UpdateRequiredError>.broadcast();
  final StreamController<ConsentRequiredError> _consentRequired =
      StreamController<ConsentRequiredError>.broadcast();

  /// Fires when the server rejects our token. Listen once, at the session.
  Stream<SignedOutSignal> get signedOut => _signedOut.stream;

  /// Fires when the server says this app version is too old.
  Stream<UpdateRequiredError> get updateRequired => _updateRequired.stream;

  /// Fires when a signed-in call hits the member notice gate (core §4.5).
  Stream<ConsentRequiredError> get consentRequired => _consentRequired.stream;

  /// Lets another part of the app report a 426 it learned elsewhere (the live
  /// channel's close 4426), so one listener shows the update screen.
  void reportUpdateRequired(UpdateRequiredError error) {
    if (!_updateRequired.isClosed) _updateRequired.add(error);
  }

  Future<ApiResponse> get(
    String path, {
    Map<String, Object?>? query,
    bool authenticate = true,
    bool retry = true,
  }) => request(
    'GET',
    path,
    query: query,
    authenticate: authenticate,
    retry: retry,
  );

  Future<ApiResponse> post(
    String path, {
    Object? body,
    bool authenticate = true,
  }) => request('POST', path, body: body, authenticate: authenticate);

  Future<ApiResponse> put(String path, {Object? body}) =>
      request('PUT', path, body: body);

  Future<ApiResponse> patch(String path, {Object? body}) =>
      request('PATCH', path, body: body);

  Future<ApiResponse> delete(
    String path, {
    Object? body,
    bool authenticate = true,
  }) => request('DELETE', path, body: body, authenticate: authenticate);

  /// Sends one request. Throws an [ApiError] for anything but a 2xx.
  ///
  /// [path] may be absolute (e.g. the live `poll_url`); [headers] are added
  /// after the interceptors' own, so a caller can send the header
  /// `Authorization: Live <ticket>` with `authenticate: false`. [receiveTimeout] overrides the
  /// client's for one call (a long-poll waits up to 25 s on the server).
  /// [retry] false sends the call once even when it is a GET: for callers
  /// that own their backoff (the live channel), so a failure reaches them
  /// at once and one try never becomes three.
  Future<ApiResponse> request(
    String method,
    String path, {
    Object? body,
    Map<String, Object?>? query,
    bool authenticate = true,
    Map<String, String>? headers,
    Duration? receiveTimeout,
    RequestCancel? cancel,
    bool retry = true,
  }) async {
    try {
      final response = await _dio.request<Object?>(
        path,
        data: body,
        queryParameters: query,
        cancelToken: cancel?._token,
        options: Options(
          method: method,
          headers: headers,
          receiveTimeout: receiveTimeout,
          extra: {
            ZinweRequestExtra.authenticate: authenticate,
            if (!retry) ZinweRequestExtra.retry: false,
          },
        ),
      );
      return ApiResponse(response.statusCode ?? 0, _emptyToNull(response.data));
    } on DioException catch (e) {
      final error = mapDioException(e);
      _signal(error, e.requestOptions);
      throw error;
    }
  }

  /// GETs raw bytes (an image), e.g. member-api F5 thumbnails. Errors are
  /// [ApiError]s like every other call; a 404 has no JSON body.
  Future<List<int>> getBytes(String path) async {
    try {
      final response = await _dio.get<List<int>>(
        path,
        options: Options(
          responseType: ResponseType.bytes,
          headers: const {'Accept': 'image/*'},
        ),
      );
      return response.data ?? const [];
    } on DioException catch (e) {
      final error = mapDioException(e);
      _signal(error, e.requestOptions);
      throw error;
    }
  }

  /// Closes the HTTP client and both signal streams.
  Future<void> close() async {
    _dio.close(force: true);
    await _signedOut.close();
    await _updateRequired.close();
    await _consentRequired.close();
  }

  void _signal(ApiError error, RequestOptions options) {
    switch (error) {
      case UnauthorizedError(:final code, :final detail)
          when options.extra[ZinweRequestExtra.authSent] == true:
        _signedOut.add(SignedOutSignal(code: code, detail: detail));
      case final UpdateRequiredError update:
        _updateRequired.add(update);
      case final ConsentRequiredError consent
          when options.extra[ZinweRequestExtra.authSent] == true:
        _consentRequired.add(consent);
      default:
        break;
    }
  }

  static Object? _emptyToNull(Object? data) =>
      data is String && data.isEmpty ? null : data;
}

/// Maps a Dio failure to the matching [ApiError]. Public for tests and for
/// any future transport (e.g. the live-channel ticket call) that uses Dio.
ApiError mapDioException(DioException e) {
  switch (e.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.transformTimeout:
      return NetworkError(NetworkFailure.timeout, cause: e);
    case DioExceptionType.connectionError:
      return NetworkError(
        NetworkFailure.offline,
        cause: e,
        beforeSend: failedBeforeSend(e.error),
      );
    case DioExceptionType.cancel:
      return NetworkError(NetworkFailure.cancelled, cause: e);
    case DioExceptionType.badCertificate:
      return NetworkError(NetworkFailure.badCertificate, cause: e);
    case DioExceptionType.unknown:
      return NetworkError(NetworkFailure.unknown, cause: e);
    case DioExceptionType.badResponse:
      return _mapStatus(e.response);
  }
}

ApiError _mapStatus(Response<Object?>? response) {
  final status = response?.statusCode ?? 0;
  final body = response?.data;
  final map = body is Map<String, Object?> ? body : const <String, Object?>{};
  final code = map['code'] is String ? map['code']! as String : null;
  final detail = map['detail'] is String ? map['detail']! as String : null;
  switch (status) {
    case 401:
      return UnauthorizedError(code: code, detail: detail);
    case 403 when code == 'consent_required':
      return ConsentRequiredError(code: code, detail: detail);
    case 426:
      return UpdateRequiredError(
        code: code,
        detail: detail,
        minVersion: _string(map['min_version']),
        latestVersion: _string(map['latest_version']),
        storeUrl: _string(map['store_url']),
      );
    case 429:
      final seconds = map['retry_after'];
      return ThrottledError(
        code: code,
        detail: detail,
        retryAfter: seconds is num
            ? Duration(milliseconds: (seconds * 1000).round())
            : _retryAfterHeader(response),
      );
    default:
      return HttpStatusError(
        statusCode: status,
        code: code,
        detail: detail,
        body: body,
        retryAfter: _retryAfterHeader(response),
      );
  }
}

Duration? _retryAfterHeader(Response<Object?>? response) {
  final value = response?.headers.value('retry-after');
  final seconds = value == null ? null : int.tryParse(value);
  return seconds == null ? null : Duration(seconds: seconds);
}

String? _string(Object? value) => value is String ? value : null;
