import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:zinwe_api/zinwe_api.dart';

import '../storage/key_value_store.dart';
import 'live_client.dart';
import 'types.dart';

/// Turns an [ApiError] from the HTTP client into the [HttpResult] the
/// machine reads, with the same body keys the server sent.
HttpResult httpResultOf(Object error) => switch (error) {
  UnauthorizedError(:final code, :final detail) => HttpFail(401, {
    'code': ?code,
    'detail': ?detail,
  }),
  ConsentRequiredError(:final detail) => HttpFail(403, {
    'code': 'consent_required',
    'detail': ?detail,
  }),
  UpdateRequiredError(
    :final detail,
    :final minVersion,
    :final latestVersion,
    :final storeUrl,
  ) =>
    HttpFail(426, {
      'code': 'update_required',
      'detail': ?detail,
      'min_version': ?minVersion,
      'latest_version': ?latestVersion,
      'store_url': ?storeUrl,
    }),
  ThrottledError(:final code, :final retryAfter) => HttpFail(429, {
    'code': ?code,
    if (retryAfter != null) 'retry_after': retryAfter.inMilliseconds / 1000,
  }),
  HttpStatusError(:final statusCode, :final code, :final detail, :final body) =>
    HttpFail(
      statusCode,
      body is Map ? body : {'code': ?code, 'detail': ?detail},
    ),
  // Network, a strange 2xx, anything else: no usable answer.
  _ => const HttpFail(0),
};

/// `wss://…` stays; `https://…` becomes `wss://…`; a root-relative path is
/// made absolute against the API base.
String toSocketUrl(String url, Uri apiBase) {
  final lower = url.toLowerCase();
  if (lower.startsWith('ws://') || lower.startsWith('wss://')) return url;
  if (lower.startsWith('http://') || lower.startsWith('https://')) {
    return 'ws${url.substring(4)}';
  }
  final scheme = apiBase.scheme == 'https' ? 'wss' : 'ws';
  final path = url.startsWith('/') ? url : '/$url';
  return '$scheme://${apiBase.authority}$path';
}

/// Opens a socket. Swapped in tests.
typedef SocketConnector = Future<WebSocket> Function(
  String url,
  Map<String, String> headers,
);

Future<WebSocket> _defaultConnect(String url, Map<String, String> headers) =>
    WebSocket.connect(url, headers: headers);

/// The real [LiveDeps]: [LiveApi] over the app's one HTTP client (so the
/// ticket carries `X-Zinwe-App` and the member token), `dart:io` WebSocket
/// and `dart:async` timers. The cursor lives in memory here; the app wraps
/// these deps in [PersistedCursorDeps] to keep it between runs.
final class IoLiveDeps implements LiveDeps {
  IoLiveDeps({
    required this._api,
    required this.apiBase,
    required this.appHeader,
    this.client = 'android',
    SocketConnector? connect,
    Random? random,
  }) : _connect = connect ?? _defaultConnect,
       _random = random ?? Random();

  final LiveApi _api;
  final Uri apiBase;

  /// `X-Zinwe-App` for the socket handshake (core §6).
  final String appHeader;
  final String client;
  StoredCursor? _cursor;
  final SocketConnector _connect;
  final Random _random;

  @override
  Future<HttpResult> requestTicket() async {
    try {
      return HttpOk(await _api.ticket(client: client));
    } on Object catch (e) {
      return httpResultOf(e);
    }
  }

  @override
  Future<HttpResult> requestConfig() async {
    try {
      return HttpOk(await _api.config());
    } on Object catch (e) {
      return httpResultOf(e);
    }
  }

  @override
  Future<HttpResult> poll(
    String url,
    String ticket,
    String? after,
    LiveAbort abort,
  ) async {
    final cancel = RequestCancel();
    abort.onAbort(cancel.cancel);
    try {
      return HttpOk(await _api.poll(url, ticket, after, cancel: cancel));
    } on Object catch (e) {
      return httpResultOf(e);
    }
  }

  @override
  LiveSocket openSocket(String url, LiveSocketHandlers handlers) => _IoSocket(
    _connect(toSocketUrl(url, apiBase), {'X-Zinwe-App': appHeader}),
    handlers,
  );

  @override
  StoredCursor? loadCursor() => _cursor;

  @override
  void saveCursor(StoredCursor value) => _cursor = value;

  @override
  Object setTimer(void Function() fn, int ms) =>
      Timer(Duration(milliseconds: ms), fn);

  @override
  void clearTimer(Object handle) => (handle as Timer).cancel();

  @override
  int now() => DateTime.now().millisecondsSinceEpoch;

  @override
  double random() => _random.nextDouble();
}

/// [LiveDeps] whose cursor is kept in a [LiveCursorStore] (core §3.8
/// "Client persistence"); everything else goes to [inner].
final class PersistedCursorDeps implements LiveDeps {
  PersistedCursorDeps(this.inner, this.cursors);

  final LiveDeps inner;
  final LiveCursorStore cursors;

  @override
  StoredCursor? loadCursor() {
    final v = cursors.value;
    return v == null
        ? null
        : StoredCursor(subject: v.subject, cursor: v.cursor);
  }

  @override
  void saveCursor(StoredCursor value) =>
      cursors.save(value.subject, value.cursor);

  @override
  Future<HttpResult> requestTicket() => inner.requestTicket();

  @override
  Future<HttpResult> requestConfig() => inner.requestConfig();

  @override
  Future<HttpResult> poll(
    String url,
    String ticket,
    String? after,
    LiveAbort abort,
  ) => inner.poll(url, ticket, after, abort);

  @override
  LiveSocket openSocket(String url, LiveSocketHandlers handlers) =>
      inner.openSocket(url, handlers);

  @override
  Object setTimer(void Function() fn, int ms) => inner.setTimer(fn, ms);

  @override
  void clearTimer(Object handle) => inner.clearTimer(handle);

  @override
  int now() => inner.now();

  @override
  double random() => inner.random();
}

final class _IoSocket implements LiveSocket {
  _IoSocket(Future<WebSocket> connecting, this._handlers) {
    unawaited(_open(connecting));
  }

  final LiveSocketHandlers _handlers;
  WebSocket? _ws;
  bool _closedByUs = false;
  bool _done = false;
  int? _closeCode;

  Future<void> _open(Future<WebSocket> connecting) async {
    WebSocket ws;
    try {
      ws = await connecting;
    } on Object {
      _finish(1006);
      return;
    }
    if (_closedByUs) {
      unawaited(ws.close(_closeCode ?? 1000));
      return;
    }
    _ws = ws;
    _handlers.onOpen();
    ws.listen(
      (data) {
        if (data is String) _handlers.onMessage(data);
      },
      onDone: () => _finish(ws.closeCode ?? 1006),
      onError: (Object _) => _finish(ws.closeCode ?? 1006),
      cancelOnError: true,
    );
  }

  void _finish(int code) {
    if (_done) return;
    _done = true;
    _handlers.onClose(code);
  }

  @override
  void send(String data) {
    final ws = _ws;
    if (ws == null || _done) throw StateError('socket not open');
    ws.add(data);
  }

  @override
  void close(int code, String reason) {
    _closedByUs = true;
    _closeCode = code;
    final ws = _ws;
    if (ws != null) unawaited(ws.close(code, reason));
  }
}
