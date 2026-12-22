import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_core/testing.dart';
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

/// Answers by `METHOD /path`, in order; anything unscripted gets 404.
final class ScriptAdapter implements HttpClientAdapter {
  final Map<String, List<(int, Object?)>> _answers = {};
  final List<RequestOptions> requests = [];

  /// Queue an answer for `method path`, e.g. `POST /api/member/auth/code/`.
  void on(String method, String path, int status, [Object? json]) =>
      _answers.putIfAbsent('$method $path', () => []).add((status, json));

  List<RequestOptions> sent(String method, String path) =>
      requests.where((r) => r.method == method && r.path == path).toList();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final queue = _answers['${options.method} ${options.path}'];
    final (status, json) = queue == null || queue.isEmpty
        ? (404, {'code': 'not_found'})
        : queue.removeAt(0);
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

/// Never answers (a request lost on a dead network).
final class HangingAdapter implements HttpClientAdapter {
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    requests.add(options);
    return Completer<ResponseBody>().future;
  }

  @override
  void close({bool force = false}) {}
}

final class FakeDeviceReader implements DeviceDetailsReader {
  const FakeDeviceReader();

  @override
  Future<DeviceDetails> read() async =>
      const DeviceDetails(deviceName: 'Pixel 8', osVersion: 'Android 15');
}

/// Answers each request with what [handler] returns: `(status, json)`.
final class FnAdapter implements HttpClientAdapter {
  FnAdapter(this.handler);

  final (int, Object?) Function(RequestOptions options) handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final (status, json) = handler(options);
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
  required TokenStore tokens,
  HttpClientAdapter? adapter,
  Future<void> Function()? serverSignOut,
  AppEnvironment? environment,
  KeyValueStore? store,
  LiveDeps? liveDeps,
  DateTime Function()? clock,
  Duration? consentWait,
  DeviceDetailsReader? deviceReader,
  StoreKeeper? storeKeeper,
  Stream<List<ConnectivityResult>>? network,
  List<Override> overrides = const [],
}) {
  final env = environment ?? testEnvironment;
  final kv = store ?? MemoryKeyValueStore();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final http = ZinweHttp(
    baseUrl: env.apiBaseUrl,
    identity: env.identity,
    scheme: env.kind.authScheme,
    readToken: tokens.read,
    retryPolicy: RetryPolicy.none,
    adapter: adapter ?? StubAdapter(204),
  );
  final container = ProviderContainer.test(
    overrides: [
      appEnvironmentProvider.overrideWithValue(env),
      tokenStoreProvider.overrideWithValue(tokens),
      zinweHttpProvider.overrideWithValue(http),
      keyValueStoreProvider.overrideWithValue(kv),
      storeKeeperProvider.overrideWithValue(
        storeKeeper ?? memoryStoreKeeper(kv),
      ),
      networkChangesProvider.overrideWithValue(network ?? const Stream.empty()),
      deviceDetailsReaderProvider.overrideWithValue(
        deviceReader ?? const FakeDeviceReader(),
      ),
      if (consentWait != null)
        consentCheckWaitProvider.overrideWithValue(consentWait),
      if (liveDeps != null) liveDepsProvider.overrideWithValue(liveDeps),
      if (clock != null) clockProvider.overrideWithValue(clock),
      if (serverSignOut != null)
        serverSignOutProvider.overrideWithValue(serverSignOut),
      ...overrides,
    ],
  );
  addTearDown(http.close);
  return container;
}

/// The `SignedIn` body from core §4.1, with [needs] for the notice.
Map<String, Object?> signedInJson({
  bool needs = true,
  String token = 'zm_new',
}) => {
  'token': token,
  'session': {'id': 's-1', 'app': 'zinwe', 'current': true},
  'member': {
    'id': 34,
    'name': 'Karan Mehta',
    'email': 'karan@acme.in',
    'role': 'design',
  },
  'company': {'id': 12, 'name': 'Kitecrest Digital'},
  'consent': {
    'version': null,
    'accepted_at': null,
    'current_version': '2026-10-22',
    'needs_acceptance': needs,
    'notice_url': '/legal/member-notice',
  },
};
