import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:zinwe_api/zinwe_api.dart';

/// A scripted [HttpClientAdapter]: each request takes the next reply.
final class FakeAdapter implements HttpClientAdapter {
  final List<RequestOptions> requests = [];
  final List<_Reply> _replies = [];

  /// Queues a JSON answer.
  void reply(int status, [Object? json, Map<String, List<String>>? headers]) {
    _replies.add(_Reply(status: status, json: json, headers: headers));
  }

  /// Queues a raw byte answer (an image).
  void replyBytes(int status, List<int> bytes, {String type = 'image/png'}) {
    _replies.add(_Reply(status: status, bytes: bytes, type: type));
  }

  /// Queues a transport failure (no answer at all).
  void fail(DioExceptionType type) => _replies.add(_Reply(failure: type));

  RequestOptions get last => requests.last;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (_replies.isEmpty) {
      throw StateError('No reply queued for ${options.method} ${options.path}');
    }
    final reply = _replies.removeAt(0);
    final failure = reply.failure;
    if (failure != null) {
      throw DioException(requestOptions: options, type: failure);
    }
    final bytes = reply.bytes;
    if (bytes != null) {
      return ResponseBody.fromBytes(
        bytes,
        reply.status,
        headers: {
          Headers.contentTypeHeader: [reply.type],
        },
      );
    }
    final json = reply.json;
    return ResponseBody.fromString(
      json == null ? '' : jsonEncode(json),
      reply.status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
        ...?reply.headers,
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

final class _Reply {
  const _Reply({
    this.status = 0,
    this.json,
    this.headers,
    this.failure,
    this.bytes,
    this.type = 'image/png',
  });

  final int status;
  final List<int>? bytes;
  final String type;
  final Object? json;
  final Map<String, List<String>>? headers;
  final DioExceptionType? failure;
}

const testIdentity = AppIdentity(
  app: 'zinwe',
  version: '1.7.0',
  build: '42',
  platform: 'android',
);

/// A [ZinweHttp] on a [FakeAdapter], with sleeps recorded instead of waited.
final class Harness {
  Harness({
    this.token = 'zm_test',
    AuthScheme scheme = AuthScheme.member,
    RetryPolicy retryPolicy = const RetryPolicy(),
  }) {
    http = ZinweHttp(
      baseUrl: Uri.parse('https://dev.backend.zinwe.io'),
      identity: testIdentity,
      scheme: scheme,
      readToken: () => token,
      retryPolicy: retryPolicy,
      adapter: adapter,
      sleep: (d) async => sleeps.add(d),
    );
  }

  final FakeAdapter adapter = FakeAdapter();
  final List<Duration> sleeps = [];
  late final ZinweHttp http;

  /// The token the client reads; change it to simulate sign-in or sign-out.
  String? token;
}
