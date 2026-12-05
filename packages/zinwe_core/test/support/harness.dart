import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_core/zinwe_core.dart';

final testEnvironment = AppEnvironment.resolve(
  kind: AppKind.member,
  flavorName: 'dev',
  appVersion: '0.1.0',
  buildNumber: '1',
);

/// Answers every request with [status] and [json].
final class StubAdapter implements HttpClientAdapter {
  StubAdapter(this.status, [this.json]);

  final int status;
  final Object? json;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      json == null ? '' : jsonEncode(json),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// A container with an in-memory token store and a stubbed HTTP client.
ProviderContainer makeContainer({
  required MemoryTokenStore tokens,
  StubAdapter? adapter,
  Future<void> Function()? serverSignOut,
}) {
  final http = ZinweHttp(
    baseUrl: testEnvironment.apiBaseUrl,
    identity: testEnvironment.identity,
    scheme: AuthScheme.member,
    readToken: tokens.read,
    retryPolicy: RetryPolicy.none,
    adapter: adapter ?? StubAdapter(204),
  );
  final container = ProviderContainer.test(
    overrides: [
      appEnvironmentProvider.overrideWithValue(testEnvironment),
      tokenStoreProvider.overrideWithValue(tokens),
      zinweHttpProvider.overrideWithValue(http),
      if (serverSignOut != null)
        serverSignOutProvider.overrideWithValue(serverSignOut),
    ],
  );
  addTearDown(http.close);
  return container;
}
