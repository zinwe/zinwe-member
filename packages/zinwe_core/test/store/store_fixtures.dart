import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_core/zinwe_core.dart';

import '../support/harness.dart';

/// The API classes over a scripted adapter.
final class Apis {
  Apis(this.adapter) {
    http = ZinweHttp(
      baseUrl: testEnvironment.apiBaseUrl,
      identity: testEnvironment.identity,
      scheme: testEnvironment.kind.authScheme,
      readToken: () async => 'zm_1',
      retryPolicy: RetryPolicy.none,
      adapter: adapter,
    );
    addTearDown(http.close);
  }

  final HttpClientAdapter adapter;
  late final ZinweHttp http;
  late final TasksApi tasks = TasksApi(http);
  late final MemberChatSource chat = MemberChatSource(MemberChatApi(http));
}

/// A fresh in-memory store.
LocalStore memoryStore({int Function()? nowMicros}) {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final db = ZinweDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  return LocalStore(db, nowMicros: nowMicros);
}

Map<String, Object?> taskJson(
  int id,
  int rev, {
  String status = 'sent',
  String updatedAt = '2026-12-20T05:00:00Z',
  Map<String, Object?>? extra,
}) => {
  'id': id,
  'rev': rev,
  'kind': 'assigned',
  'title': 'Task $id',
  'status': status,
  'created_at': '2026-12-01T05:00:00Z',
  'updated_at': updatedAt,
  ...?extra,
};

Map<String, Object?> page(
  List<Map<String, Object?>> results, {
  String? next,
  String serverTime = '2026-12-22T06:00:00Z',
}) => {'results': results, 'next_cursor': next, 'server_time': serverTime};

Map<String, Object?> lineJson(
  int id, {
  String body = 'hi',
  int memberId = 4,
  String at = '2026-12-22T05:00:00Z',
  String? clientRef,
}) => {
  'id': id,
  'by': {'kind': 'member', 'member_id': memberId, 'name': 'Priya'},
  'body': body,
  'reply_to': null,
  'task_id': null,
  'system': false,
  'edited': false,
  'edited_at': null,
  'deleted': false,
  'at': at,
  'seen_by': <Object?>[],
  'file': null,
  'client_ref': ?clientRef,
};

Map<String, Object?> conversationJson(int id, {String name = 'Design'}) => {
  'id': id,
  'kind': 'group',
  'name': name,
  'unread': 0,
};

LiveEvent event(
  String id,
  String type,
  Map<String, Object?> data, {
  String at = '2026-12-22T05:00:00Z',
  bool fetch = false,
}) => LiveEvent(id: id, type: type, at: at, data: data, fetch: fetch);

/// `METHOD path` of every request, in order.
List<String> calls(FnAdapter adapter) => [
  for (final r in adapter.requests) '${r.method} ${r.path}',
];

/// What [GateAdapter] answers: `(status, json)`, or a throw.
typedef Answer = Future<(int, Object?)> Function(RequestOptions o);

/// An adapter whose answers may wait (a request still out when the app is
/// killed) or fail like a dead network.
final class GateAdapter implements HttpClientAdapter {
  GateAdapter(this.answer);

  Answer answer;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final (status, json) = await answer(options);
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

  List<RequestOptions> sent(String method, String path) =>
      requests.where((r) => r.method == method && r.path == path).toList();
}

/// A connect failure: the connection never opened, so the request never
/// reached the server (Dio wraps the SocketException as connectionError).
Never offline(RequestOptions o) => throw DioException.connectionError(
  requestOptions: o,
  reason: 'offline',
  error: const SocketException('Network is unreachable'),
);

/// The connection dropped after the request went out: it may have landed.
Never dropped(RequestOptions o) => throw DioException.connectionError(
  requestOptions: o,
  reason: 'Connection closed before full header was received',
  error: const HttpException(
    'Connection closed before full header was received',
  ),
);
