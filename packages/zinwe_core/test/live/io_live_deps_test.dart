// MB4: the real transports: ApiError → HttpResult, socket URLs, the
// ticket and poll calls through ZinweHttp, and dart:io WebSocket against a
// local server.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_core/zinwe_core.dart';

import '../support/harness.dart';

(IoLiveDeps, ScriptAdapter) deps({SocketConnector? connect}) {
  final adapter = ScriptAdapter();
  final c = makeContainer(tokens: MemoryTokenStore('zm_1'), adapter: adapter);
  return (
    IoLiveDeps(
      api: c.read(liveApiProvider),
      apiBase: Uri.parse('https://dev.backend.zinwe.io'),
      appHeader: 'zinwe/1.7.0 (android; 42)',
      connect: connect,
    ),
    adapter,
  );
}

void main() {
  test('API errors become the bodies the machine reads', () {
    HttpFail fail(Object e) => httpResultOf(e) as HttpFail;
    expect(fail(const UnauthorizedError(code: 'session_revoked')).body, {
      'code': 'session_revoked',
    });
    expect(fail(const UnauthorizedError()).status, 401);
    expect(fail(const ConsentRequiredError()).body, {
      'code': 'consent_required',
    });
    final update = fail(
      const UpdateRequiredError(minVersion: '1.7.2', storeUrl: 'u'),
    );
    expect(update.status, 426);
    expect(update.body, {
      'code': 'update_required',
      'min_version': '1.7.2',
      'store_url': 'u',
    });
    expect(fail(const ThrottledError(retryAfter: Duration(seconds: 7))).body, {
      'retry_after': 7.0,
    });
    expect(
      fail(const HttpStatusError(statusCode: 403, code: 'live_off')).body,
      {'code': 'live_off'},
    );
    expect(fail(const HttpStatusError(statusCode: 502)).status, 502);
    expect(fail(const NetworkError(NetworkFailure.offline)).status, 0);
    expect(fail(const ResponseFormatError('x')).status, 0);
  });

  test('socket URLs: wss stays, https becomes wss, a path joins the API', () {
    final api = Uri.parse('https://dev.backend.zinwe.io');
    expect(
      toSocketUrl('wss://zinwe.io/live/ws', api),
      'wss://zinwe.io/live/ws',
    );
    expect(
      toSocketUrl('https://zinwe.io/live/ws', api),
      'wss://zinwe.io/live/ws',
    );
    expect(toSocketUrl('/live/ws', api), 'wss://dev.backend.zinwe.io/live/ws');
    expect(
      toSocketUrl('live/ws', Uri.parse('http://10.0.2.2:8000')),
      'ws://10.0.2.2:8000/live/ws',
    );
  });

  test('ticket asks for the android client; a refusal keeps its code; poll '
      'carries only the ticket', () async {
    final (d, adapter) = deps();
    adapter
      ..on('POST', '/api/live/ticket/', 200, {
        'enabled': false,
        'reason': 'plan',
      })
      ..on('POST', '/api/live/ticket/', 403, {'code': 'consent_required'})
      ..on('GET', 'https://fake.test/live/poll', 200, {'events': <Object?>[]});
    final ok = await d.requestTicket() as HttpOk;
    expect(ok.body, {'enabled': false, 'reason': 'plan'});
    expect(adapter.requests.first.data, {'client': 'android'});
    final refused = await d.requestTicket() as HttpFail;
    expect(refused.status, 403);
    expect(refused.body, {'code': 'consent_required'});
    final config = await d.requestConfig() as HttpFail;
    expect(config.status, 404);
    final polled = await d.poll(
      'https://fake.test/live/poll',
      'tk9',
      '10240',
      LiveAbort(),
    );
    expect(polled, isA<HttpOk>());
    final sent = adapter.requests.last;
    expect(sent.headers['Authorization'], 'Live tk9');
    expect(sent.queryParameters, {'after': '10240', 'wait': 25});
  });

  test('a socket that cannot connect reports close 1006', () async {
    final (d, _) = deps(
      connect: (_, _) => Future.error(const SocketException('refused')),
    );
    final closed = Completer<int>();
    d.openSocket(
      'wss://nowhere/live/ws',
      LiveSocketHandlers(
        onOpen: () => fail('no open'),
        onMessage: (_) {},
        onClose: closed.complete,
      ),
    );
    expect(await closed.future, 1006);
  });

  test('dart:io WebSocket: open, frames both ways, the app header, the '
      "server's close code", () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    String? appHeader;
    server.listen((request) async {
      appHeader = request.headers.value('X-Zinwe-App');
      final ws = await WebSocketTransformer.upgrade(request);
      ws.listen((data) {
        ws
          ..add('{"t":"ready","echo":$data}')
          ..close(4409, 'replaced');
      });
    });
    final (d, _) = deps();
    final opened = Completer<void>();
    final messages = <String>[];
    final closed = Completer<int>();
    final sock = d.openSocket(
      'ws://127.0.0.1:${server.port}/live/ws',
      LiveSocketHandlers(
        onOpen: opened.complete,
        onMessage: messages.add,
        onClose: closed.complete,
      ),
    );
    await opened.future;
    sock.send('{"op":"auth"}');
    expect(await closed.future, 4409);
    expect(messages, ['{"t":"ready","echo":{"op":"auth"}}']);
    expect(appHeader, 'zinwe/1.7.0 (android; 42)');
  });
}
