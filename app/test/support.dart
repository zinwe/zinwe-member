import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_app/src/app.dart';
import 'package:zinwe_app/src/data.dart';
import 'package:zinwe_app/src/platform/outside.dart';
import 'package:zinwe_core/testing.dart';
import 'package:zinwe_core/zinwe_core.dart';

final testEnvironment = AppEnvironment.resolve(
  kind: AppKind.member,
  flavorName: 'dev',
  appVersion: '0.1.0',
  buildNumber: '1',
);

/// Answers by `METHOD /path`, in order; anything unscripted gets 404.
final class ScriptAdapter implements HttpClientAdapter {
  final Map<String, List<(int, Object?)>> _answers = {};
  final List<RequestOptions> requests = [];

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

final class FakeDeviceReader implements DeviceDetailsReader {
  const FakeDeviceReader();

  @override
  Future<DeviceDetails> read() async =>
      const DeviceDetails(deviceName: 'Pixel 8', osVersion: 'Android 15');
}

final class FakeOpener implements LinkOpener {
  final List<Uri> opened = [];

  @override
  Future<bool> open(Uri url) async {
    opened.add(url);
    return true;
  }
}

final class FakeUpdater implements AppUpdater {
  FakeUpdater(this.outcome);

  UpdateOutcome outcome;
  final List<Uri?> calls = [];

  @override
  Future<UpdateOutcome> update({Uri? storeUrl}) async {
    calls.add(storeUrl);
    return outcome;
  }
}

/// Everything a widget test needs to drive the app offline.
final class Rig {
  Rig({String? token})
    : tokens = MemoryTokenStore(token),
      adapter = ScriptAdapter(),
      server = FakeLiveServer();

  final MemoryTokenStore tokens;
  final ScriptAdapter adapter;
  final FakeLiveServer server;
  final FakeOpener opener = FakeOpener();
  final FakeUpdater updater = FakeUpdater(UpdateOutcome.started);
  FakePushMessaging push = FakePushMessaging(available: false);
  final FakeNotifyBridge notify = FakeNotifyBridge();
  DateTime now = DateTime.utc(2026, 12, 10, 9);

  Future<void> pump(WidgetTester tester) async {
    final env = testEnvironment;
    final http = ZinweHttp(
      baseUrl: env.apiBaseUrl,
      identity: env.identity,
      scheme: env.kind.authScheme,
      readToken: tokens.read,
      retryPolicy: RetryPolicy.none,
      adapter: adapter,
    );
    addTearDown(http.close);
    final kv = MemoryKeyValueStore();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appEnvironmentProvider.overrideWithValue(env),
          tokenStoreProvider.overrideWithValue(tokens),
          zinweHttpProvider.overrideWithValue(http),
          keyValueStoreProvider.overrideWithValue(kv),
          storeKeeperProvider.overrideWithValue(memoryStoreKeeper(kv)),
          networkChangesProvider.overrideWithValue(const Stream.empty()),
          deviceDetailsReaderProvider.overrideWithValue(
            const FakeDeviceReader(),
          ),
          liveDepsProvider.overrideWithValue(server.deps()),
          clockProvider.overrideWithValue(() => now),
          linkOpenerProvider.overrideWithValue(opener),
          appUpdaterProvider.overrideWithValue(updater),
          pushMessagingProvider.overrideWithValue(push),
          notifyBridgeProvider.overrideWithValue(notify),
          notifyDispatcherHandleProvider.overrideWithValue(null),
          ...memberFileOverrides,
        ],
        child: const ZinweApp(),
      ),
    );
    await tester.pumpAndSettle();
  }
}

/// `GET /api/member/me/` (core §4.3).
Map<String, Object?> meJson({bool needs = false, String? filesSend}) => {
  'files_send': ?filesSend,
  'member': {
    'id': 34,
    'name': 'Karan Mehta',
    'email': 'karan@acme.in',
    'role': 'Designer',
  },
  'company': {'id': 12, 'name': 'Kitecrest Digital'},
  'session': {'id': 's-1', 'current': true, 'device_name': 'Pixel 8'},
  'consent': {
    'current_version': '2026-10-22',
    'needs_acceptance': needs,
    'notice_url': '/legal/member-notice',
  },
};

/// The `SignedIn` answer (core §4.1).
Map<String, Object?> signedInJson({bool needs = false}) => {
  'token': 'zm_new',
  'session': {'id': 's-1', 'app': 'zinwe', 'current': true},
  'member': {'id': 34, 'name': 'Karan Mehta', 'email': 'karan@acme.in'},
  'company': {'id': 12, 'name': 'Kitecrest Digital'},
  'consent': {
    'current_version': '2026-10-22',
    'needs_acceptance': needs,
    'notice_url': '/legal/member-notice',
  },
};
