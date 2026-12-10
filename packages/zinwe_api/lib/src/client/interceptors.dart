import 'dart:async';
import 'dart:math';

import 'package:dio/dio.dart';

import 'app_identity.dart';
import 'retry_policy.dart';

/// Reads the current token, or null when signed out.
typedef TokenReader = FutureOr<String?> Function();

/// Waits for [duration]. Replaced in tests so retries don't sleep.
typedef Sleep = Future<void> Function(Duration duration);

/// `RequestOptions.extra` keys used by the Zinwe interceptors.
abstract final class ZinweRequestExtra {
  /// Set to false on a request that must go without a token (sign-in calls).
  static const String authenticate = 'zinwe.authenticate';

  /// Set by [AuthInterceptor] when it attached a token. A 401 only signs the
  /// session out when this is true.
  static const String authSent = 'zinwe.authSent';

  /// How many retries this request has had so far.
  static const String retryCount = 'zinwe.retryCount';

  /// Set to false on a request that must never be retried here, because its
  /// caller owns the backoff (the live channel's config and long-poll calls).
  static const String retry = 'zinwe.retry';
}

/// Adds `X-Zinwe-App: <app>/<version> (<platform>; <build>)` (core §6).
final class AppHeaderInterceptor extends Interceptor {
  AppHeaderInterceptor(this.identity);

  static const String headerName = 'X-Zinwe-App';

  final AppIdentity identity;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.headers[headerName] = identity.headerValue;
    handler.next(options);
  }
}

/// Adds `Authorization: <Member|Token> <token>` when a token is stored and the
/// request did not opt out with [ZinweRequestExtra.authenticate] = false.
final class AuthInterceptor extends Interceptor {
  AuthInterceptor({required this.scheme, required this.readToken});

  final AuthScheme scheme;
  final TokenReader readToken;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final wantsAuth = options.extra[ZinweRequestExtra.authenticate] != false;
    if (wantsAuth) {
      final token = await readToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = '${scheme.headerPrefix} $token';
        options.extra[ZinweRequestExtra.authSent] = true;
      }
    }
    handler.next(options);
  }
}

/// Retries idempotent requests per [RetryPolicy]. Non-idempotent requests
/// (POST, PUT, PATCH, DELETE) are never retried here: a sign-in code or a
/// sent message must not go twice.
final class RetryInterceptor extends Interceptor {
  RetryInterceptor({
    required this.dio,
    required this.policy,
    Sleep? sleep,
    Random? random,
  }) : _sleep = sleep ?? Future<void>.delayed,
       _random = random ?? Random();

  final Dio dio;
  final RetryPolicy policy;
  final Sleep _sleep;
  final Random _random;

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;
    final done = (options.extra[ZinweRequestExtra.retryCount] as int?) ?? 0;
    if (done >= policy.maxRetries || !_isRetryable(err)) {
      handler.next(err);
      return;
    }
    final attempt = done + 1;
    await _sleep(policy.delayFor(attempt, _random));
    options.extra[ZinweRequestExtra.retryCount] = attempt;
    try {
      handler.resolve(await dio.fetch<Object?>(options));
    } on DioException catch (e) {
      handler.next(e);
    }
  }

  bool _isRetryable(DioException err) {
    final method = err.requestOptions.method.toUpperCase();
    if (!RetryPolicy.idempotentMethods.contains(method)) return false;
    if (err.requestOptions.extra[ZinweRequestExtra.retry] == false) {
      return false;
    }
    return switch (err.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.receiveTimeout ||
      DioExceptionType.connectionError => true,
      DioExceptionType.badResponse => RetryPolicy.retryableStatuses.contains(
        err.response?.statusCode,
      ),
      _ => false,
    };
  }
}
