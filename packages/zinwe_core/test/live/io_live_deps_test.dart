// MB4: the real transports: ApiError → HttpResult, socket URLs, the
// ticket and poll calls through ZinweHttp, and dart:io WebSocket against a
// local server.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_core/zinwe_core.dart';

import '../support/harness.dart';

(IoLiveDeps, ScriptAdapter) deps({SocketConnector? connect, Uri? apiBase}) {
  final adapter = ScriptAdapter();
  final c = makeContainer(tokens: MemoryTokenStore('zm_1'), adapter: adapter);
  return (
    IoLiveDeps(
      api: c.read(liveApiProvider),
      apiBase: apiBase ?? Uri.parse('https://dev.backend.zinwe.io'),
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
      ..on('GET', 'https://dev.backend.zinwe.io/live/poll', 200, {
        'events': <Object?>[],
      });
    final ok = await d.requestTicket() as HttpOk;
    expect(ok.body, {'enabled': false, 'reason': 'plan'});
    expect(adapter.requests.first.data, {'client': 'android'});
    final refused = await d.requestTicket() as HttpFail;
    expect(refused.status, 403);
    expect(refused.body, {'code': 'consent_required'});
    final config = await d.requestConfig() as HttpFail;
    expect(config.status, 404);
    final polled = await d.poll(
      'https://dev.backend.zinwe.io/live/poll',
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
    // A local http API (dev flavour override) may use ws://.
    final (d, _) = deps(apiBase: Uri.parse('http://127.0.0.1:${server.port}'));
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

  // Review a1a #9: tickets never travel in clear text or to another host.
  group('TLS only over an https API', () {
    final api = Uri.parse('https://dev.backend.zinwe.io');
    test('which live URLs pass', () {
      bool ws(String u) => isSafeLiveUrl(u, api, socket: true);
      bool poll(String u) => isSafeLiveUrl(u, api, socket: false);
      expect(ws('wss://dev.backend.zinwe.io/live/ws'), isTrue);
      expect(ws('https://dev.backend.zinwe.io/live/ws'), isTrue);
      expect(ws('/live/ws'), isTrue);
      expect(ws('wss://DEV.backend.zinwe.io:443/live/ws'), isTrue);
      expect(ws('ws://dev.backend.zinwe.io/live/ws'), isFalse);
      expect(ws('http://dev.backend.zinwe.io/live/ws'), isFalse);
      expect(ws('wss://evil.example/live/ws'), isFalse);
      expect(ws('wss://dev.backend.zinwe.io:8443/live/ws'), isFalse);
      expect(ws('//evil.example/live/ws'), isFalse);
      expect(ws(''), isFalse);
      expect(poll('https://dev.backend.zinwe.io/live/poll'), isTrue);
      expect(poll('/live/poll'), isTrue);
      expect(poll('http://dev.backend.zinwe.io/live/poll'), isFalse);
      expect(poll('wss://dev.backend.zinwe.io/live/poll'), isFalse);
      final local = Uri.parse('http://10.0.2.2:8000');
      expect(
        isSafeLiveUrl('ws://10.0.2.2:8000/live/ws', local, socket: true),
        isTrue,
      );
      expect(
        isSafeLiveUrl('http://10.0.2.2:8000/live/poll', local, socket: false),
        isTrue,
      );
    });

    test('a ticket with ws:// or http:// URLs reads as a bad answer; the '
        'machine never opens them', () async {
      final (d, adapter) = deps();
      adapter
        ..on('POST', '/api/live/ticket/', 200, {
          'enabled': true,
          'transport': 'ws',
          'ticket': 'tk',
          'ws_url': 'ws://dev.backend.zinwe.io/live/ws',
          'poll_url': 'http://dev.backend.zinwe.io/live/poll',
          'head': '1',
          'subject': 'm1',
        })
        ..on('POST', '/api/live/ticket/', 200, {
          'enabled': true,
          'transport': 'ws',
          'ticket': 'tk',
          'ws_url': 'wss://dev.backend.zinwe.io/live/ws',
          'poll_url': 'http://dev.backend.zinwe.io/live/poll',
          'head': '1',
          'subject': 'm1',
        });
      final bad = await d.requestTicket() as HttpOk;
      expect(readTicket(bad.body, LiveMode.ws), isNull);
      expect(readTicket(bad.body, LiveMode.poll), isNull);
      // A safe socket URL still works; the unsafe poll URL is gone.
      final half = await d.requestTicket() as HttpOk;
      expect(readTicket(half.body, LiveMode.ws)?.wsUrl, contains('wss://'));
      expect(readTicket(half.body, LiveMode.poll), isNull);

      final r = step(
        LiveState(const LiveClientInfo(app: 'android', version: '1')),
        const StartInput(),
        const StepContext(now: 0, rand: 0.5),
      );
      final t = r.effects.whereType<FetchTicketEffect>().single;
      final after = step(
        r.state,
        TicketResultInput(t.gen, bad),
        const StepContext(now: 0, rand: 0.5),
      );
      expect(after.state.reason, 'ticket_bad_answer');
      expect(after.effects.whereType<OpenSocketEffect>(), isEmpty);
    });

    test('poll and socket refuse an unsafe URL without a request', () async {
      final (d, adapter) = deps();
      final polled = await d.poll(
        'http://dev.backend.zinwe.io/live/poll',
        'tk',
        null,
        LiveAbort(),
      );
      expect((polled as HttpFail).status, 0);
      expect(adapter.requests, isEmpty);
      var connects = 0;
      final (d2, _) = deps(
        connect: (_, _) async {
          connects++;
          throw const SocketException('no');
        },
      );
      final closed = Completer<int>();
      d2.openSocket(
        'ws://dev.backend.zinwe.io/live/ws',
        LiveSocketHandlers(
          onOpen: () => fail('no open'),
          onMessage: (_) {},
          onClose: closed.complete,
        ),
      );
      expect(await closed.future, 1006);
      expect(connects, 0);
    });
  });
}
