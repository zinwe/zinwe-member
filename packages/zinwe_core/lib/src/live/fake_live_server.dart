import 'dart:async';
import 'dart:convert';

import 'live_client.dart';
import 'types.dart';

/// A manual clock: timers fire only when a test calls [advance].
final class FakeClock {
  int now = 1000000;
  int _nextId = 1;
  final List<({int id, int at, void Function() fn})> _timers = [];

  int setTimeout(void Function() fn, int ms) {
    final id = _nextId++;
    _timers.add((id: id, at: now + (ms < 0 ? 0 : ms), fn: fn));
    return id;
  }

  void clearTimeout(Object? id) => _timers.removeWhere((t) => t.id == id);

  /// Pending timers, soonest first: how long until each fires.
  List<int> pending() => (_timers.map((t) => t.at - now).toList()..sort());

  /// Move time forward, firing due timers in order (timers they set fire too
  /// when due).
  void advance(int ms) {
    final end = now + ms;
    for (;;) {
      final due = _timers.where((t) => t.at <= end).toList()
        ..sort((a, b) => a.at != b.at ? a.at - b.at : a.id - b.id);
      if (due.isEmpty) break;
      final first = due.first;
      _timers.remove(first);
      if (first.at > now) now = first.at;
      first.fn();
    }
    now = end;
  }
}

/// Let pending futures and queued socket frames run.
Future<void> settle() async {
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
}

/// One socket on the fake server.
final class FakeSocket implements LiveSocket {
  FakeSocket(this._server, this.url, this._handlers);

  final FakeLiveServer _server;
  final String url;
  final LiveSocketHandlers _handlers;

  /// Frames the client sent (parsed).
  final List<Map<String, Object?>> sent = [];
  bool open = false;
  bool closed = false;

  /// `client` or `server`.
  String? closedBy;
  int? closeCode;

  /// Server side: subject once `auth` passed.
  String? subject;
  bool synced = false;

  @override
  void send(String data) {
    if (closed) throw StateError('socket closed');
    final frame = (jsonDecode(data) as Map).cast<String, Object?>();
    sent.add(frame);
    _server._onClientFrame(this, frame);
  }

  @override
  void close(int code, String reason) {
    if (closed) return;
    closed = true;
    open = false;
    closedBy = 'client';
    closeCode = code;
    scheduleMicrotask(() => _handlers.onClose(code));
  }

  /// Server → client frame (async, in order).
  void push(Map<String, Object?> frame) {
    if (closed) return;
    final data = jsonEncode(frame);
    scheduleMicrotask(() {
      if (!closed) _handlers.onMessage(data);
    });
  }

  /// Server closes this socket, optionally after a `closing` frame.
  void serverClose(int code, [String? reason]) {
    if (closed) return;
    if (reason != null) push({'t': 'closing', 'code': code, 'reason': reason});
    scheduleMicrotask(() {
      if (closed) return;
      closed = true;
      open = false;
      closedBy = 'server';
      closeCode = code;
      _handlers.onClose(code);
    });
  }

  void _acceptOpen() {
    scheduleMicrotask(() {
      if (closed) return;
      open = true;
      _handlers.onOpen();
    });
  }
}

final class _StoredEvent {
  _StoredEvent(this.event, this.subject, this.createdAt);
  final LiveEvent event;
  final String subject;
  final int createdAt;
}

final class _OpenPoll {
  _OpenPoll(this.subject, this.after, this.completer);
  final String subject;
  final String? after;
  final Completer<HttpResult> completer;
  int timer = 0;
}

/// Real-looking server time for frame `server_time`.
String isoAt(int ms) =>
    DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toIso8601String();

/// A fake live server for tests (core §10.2): Django's ticket / config
/// endpoints and z_live's socket and long-poll, in memory, on a fake clock.
/// A port of the web client's `fakeServer.ts`: handshake, replay from a
/// cursor (with late fills), `synced`, `resync`, live events, `hb`,
/// `closing` + close codes, single-use tickets, long-poll with
/// `next_ticket`, and forced failures.
final class FakeLiveServer {
  FakeLiveServer({
    this.subject = 'm34',
    this.head = 10240,
    this.transport = 'ws',
    this.heartbeatS = 25,
  });

  final FakeClock clock = FakeClock();
  String subject;
  String transport;
  int heartbeatS;

  /// Highest event id handed out.
  int head;

  /// Ids ≤ this are gone (48 h retention): `cursor_too_old`.
  int oldestKept = 0;

  /// Live on? When false, tickets answer `enabled: false`.
  bool enabled = true;
  String offReason = 'company_off';
  int offRecheckS = 900;

  /// Server clock offset from the fake local clock.
  int serverOffsetMs = 0;

  /// Results for the next calls, in order (then normal answers again).
  final List<HttpResult> ticketQueue = [];
  final List<HttpResult> configQueue = [];
  final List<HttpResult> pollQueue = [];

  /// The next N socket opens fail (closed 1006 before open).
  int failNextSockets = 0;
  final List<_StoredEvent> _events = [];
  final List<FakeSocket> sockets = [];
  int ticketCalls = 0;
  int configCalls = 0;
  final List<({String url, String ticket, String? after})> pollCalls = [];

  /// Cursor writes, interleaved with applied event ids by the test.
  final List<String> trace = [];
  StoredCursor? stored;
  double rand = 0.5;

  /// Answer `ping` with `pong` (false = a dead path that still looks open).
  bool answerPings = true;
  final Map<String, int> _issued = {};
  final Set<String> _used = {};
  int _ticketN = 0;
  final List<_OpenPoll> _openPolls = [];

  String serverTime() => isoAt(clock.now + serverOffsetMs);

  /// Save an event for [forSubject] (default: the server's subject) and send
  /// it to synced sockets / open polls.
  LiveEvent emit(
    String type,
    Object? data, {
    String? forSubject,
    int? id,
    String? at,
    bool fetch = false,
  }) {
    final eventId = id ?? ++head;
    if (eventId > head) head = eventId;
    final ev = LiveEvent(
      id: '$eventId',
      type: type,
      at: at ?? serverTime(),
      data: data,
      fetch: fetch,
    );
    final owner = forSubject ?? subject;
    _events.add(_StoredEvent(ev, owner, clock.now));
    for (final s in sockets) {
      if (s.synced && !s.closed && s.subject == owner) {
        s.push({
          't': 'ev',
          'id': ev.id,
          'cursor': '$head',
          'type': type,
          'at': ev.at,
          'data': data,
          if (fetch) 'fetch': true,
        });
      }
    }
    for (final p in _openPolls.where((p) => p.subject == owner).toList()) {
      _answerPoll(p);
    }
    return ev;
  }

  /// `hb` to every open socket.
  void heartbeat() {
    for (final s in live()) {
      s.push({'t': 'hb', 'cursor': '$head', 'server_time': serverTime()});
    }
  }

  List<FakeSocket> live() => sockets.where((s) => !s.closed).toList();

  FakeSocket? get last => sockets.isEmpty ? null : sockets.last;

  void closeAll(int code, [String? reason]) {
    for (final s in live()) {
      s.serverClose(code, reason);
    }
  }

  String _newTicket() {
    final t = 'tk${++_ticketN}';
    _issued[t] = clock.now;
    return t;
  }

  HttpResult _ticketAnswer() {
    if (!enabled) {
      return HttpOk({
        'enabled': false,
        'reason': offReason,
        'recheck_s': offRecheckS,
      });
    }
    return HttpOk({
      'enabled': true,
      'transport': transport,
      'ticket': _newTicket(),
      'expires_in': 60,
      'ws_url': 'wss://fake.test/live/ws',
      'poll_url': 'https://fake.test/live/poll',
      'head': '$head',
      'heartbeat_s': heartbeatS,
      'subject': subject,
    });
  }

  /// Rows after [cursor]: id > cursor, plus late fills (last 10 min).
  List<_StoredEvent> _rowsAfter(String owner, String? cursor) {
    final c = cursor == null ? head : int.parse(cursor);
    return _events
        .where(
          (e) =>
              e.subject == owner &&
              (int.parse(e.event.id) > c || clock.now - e.createdAt <= 600000),
        )
        .toList()
      ..sort((a, b) => int.parse(a.event.id) - int.parse(b.event.id));
  }

  Map<String, Object?> _evFrame(LiveEvent e, String cursor) => {
    't': 'ev',
    'id': e.id,
    'cursor': cursor,
    'type': e.type,
    'at': e.at,
    'data': e.data,
    if (e.fetch) 'fetch': true,
  };

  void _onClientFrame(FakeSocket sock, Map<String, Object?> frame) {
    if (frame['op'] == 'auth') {
      final ticket = '${frame['ticket']}';
      final issuedAt = _issued[ticket];
      if (issuedAt == null ||
          _used.contains(ticket) ||
          clock.now - issuedAt > 60000) {
        sock.serverClose(4401, 'ticket');
        return;
      }
      _used.add(ticket);
      sock.subject = subject;
      final raw = frame['cursor'];
      final cursor = raw == null ? null : '$raw';
      sock.push({
        't': 'ready',
        'subject': subject,
        'cursor': cursor,
        'heartbeat_s': heartbeatS,
        'server_time': serverTime(),
      });
      if (cursor != null && int.parse(cursor) > head) {
        sock
          ..push({'t': 'resync', 'reason': 'cursor_unknown', 'cursor': '$head'})
          ..synced = true;
        return;
      }
      if (cursor != null && int.parse(cursor) < oldestKept) {
        sock
          ..push({'t': 'resync', 'reason': 'cursor_too_old', 'cursor': '$head'})
          ..synced = true;
        return;
      }
      final rows = _rowsAfter(subject, cursor);
      if (rows.length > 500) {
        sock
          ..push({
            't': 'resync',
            'reason': 'backlog_too_big',
            'cursor': '$head',
          })
          ..synced = true;
        return;
      }
      for (final r in rows) {
        sock.push(_evFrame(r.event, r.event.id));
      }
      sock
        ..push({'t': 'synced', 'cursor': '$head', 'replayed': rows.length})
        ..synced = true;
      return;
    }
    if (frame['op'] == 'ping') {
      if (answerPings) sock.push({'t': 'pong', 'n': frame['n']});
    }
    // typing: recorded in `sent` only.
  }

  void _answerPoll(_OpenPoll p) {
    _openPolls.remove(p);
    clock.clearTimeout(p.timer);
    final rows = _rowsAfter(p.subject, p.after);
    if (p.completer.isCompleted) return;
    p.completer.complete(
      HttpOk({
        'events': [
          for (final r in rows)
            {
              'id': r.event.id,
              'type': r.event.type,
              'at': r.event.at,
              'data': r.event.data,
              if (r.event.fetch) 'fetch': true,
            },
        ],
        'cursor': '$head',
        'server_time': serverTime(),
        'next_ticket': _newTicket(),
      }),
    );
  }

  /// [LiveDeps] backed by this server and its clock.
  LiveDeps deps() => _FakeDeps(this);
}

final class _FakeDeps implements LiveDeps {
  _FakeDeps(this.s);
  final FakeLiveServer s;

  @override
  Future<HttpResult> requestTicket() {
    s.ticketCalls += 1;
    if (s.ticketQueue.isNotEmpty) {
      return Future.value(s.ticketQueue.removeAt(0));
    }
    return Future.value(s._ticketAnswer());
  }

  @override
  Future<HttpResult> requestConfig() {
    s.configCalls += 1;
    if (s.configQueue.isNotEmpty) {
      return Future.value(s.configQueue.removeAt(0));
    }
    return Future.value(
      HttpOk({'enabled': s.enabled, 'transport': s.transport}),
    );
  }

  @override
  Future<HttpResult> poll(
    String url,
    String ticket,
    String? after,
    LiveAbort abort,
  ) {
    s.pollCalls.add((url: url, ticket: ticket, after: after));
    if (s.pollQueue.isNotEmpty) return Future.value(s.pollQueue.removeAt(0));
    final issuedAt = s._issued[ticket];
    if (issuedAt == null || s.clock.now - issuedAt > 120000) {
      return Future.value(const HttpFail(401, {'code': 'ticket'}));
    }
    if (!s.enabled) {
      return Future.value(const HttpFail(403, {'code': 'live_off'}));
    }
    if (after != null && int.parse(after) < s.oldestKept) {
      return Future.value(
        HttpOk({
          'resync': true,
          'reason': 'cursor_too_old',
          'cursor': '${s.head}',
          'server_time': s.serverTime(),
          'next_ticket': s._newTicket(),
        }),
      );
    }
    final p = _OpenPoll(s.subject, after, Completer<HttpResult>());
    final since = after == null ? s.head : int.parse(after);
    final hasRows = s._events.any(
      (e) => e.subject == s.subject && int.parse(e.event.id) > since,
    );
    s._openPolls.add(p);
    if (hasRows) {
      s._answerPoll(p);
    } else {
      p.timer = s.clock.setTimeout(() => s._answerPoll(p), 25000);
      abort.onAbort(() {
        s._openPolls.remove(p);
        s.clock.clearTimeout(p.timer);
      });
    }
    return p.completer.future;
  }

  @override
  LiveSocket openSocket(String url, LiveSocketHandlers handlers) {
    final sock = FakeSocket(s, url, handlers);
    s.sockets.add(sock);
    if (s.failNextSockets > 0) {
      s.failNextSockets -= 1;
      sock.serverClose(1006);
    } else {
      sock._acceptOpen();
    }
    return sock;
  }

  @override
  StoredCursor? loadCursor() => s.stored;

  @override
  void saveCursor(StoredCursor value) {
    s
      ..stored = value
      ..trace.add('store:${value.cursor}');
  }

  @override
  Object setTimer(void Function() fn, int ms) => s.clock.setTimeout(fn, ms);

  @override
  void clearTimer(Object handle) => s.clock.clearTimeout(handle);

  @override
  int now() => s.clock.now;

  @override
  double random() => s.rand;
}
