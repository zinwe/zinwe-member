// Live channel (MB4): the driver against the in-memory fake server on a
// fake clock (core §10.2). Ported from the web client's driver tests.
import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_core/testing.dart';
import 'package:zinwe_core/zinwe_core.dart';

const info = LiveClientInfo(app: 'android', version: '1.7.0');

final class Rig {
  Rig(this.server) : client = LiveClient(server.deps(), info) {
    client
      ..on((n) {
        notes.add(n);
        if (n is EventNote) server.trace.add('apply:${n.event.id}');
      })
      ..onStatus(statuses.add);
  }

  final FakeLiveServer server;
  final LiveClient client;
  final List<LiveNote> notes = [];
  final List<LiveStatus> statuses = [];

  List<EventNote> get events => notes.whereType<EventNote>().toList();
  List<T> kinds<T extends LiveNote>() => notes.whereType<T>().toList();
}

Rig setup({String transport = 'ws', String subject = 'm34'}) =>
    Rig(FakeLiveServer(transport: transport, subject: subject));

Future<Rig> started({String transport = 'ws'}) async {
  final t = setup(transport: transport);
  t.client.start();
  await settle();
  return t;
}

/// Small steps so future chains between timers run as they would live.
Future<void> advance(FakeLiveServer server, int ms, [int stepMs = 250]) async {
  var left = ms;
  while (left > 0) {
    final d = left < stepMs ? left : stepMs;
    server.clock.advance(d);
    left -= d;
    await settle();
  }
}

void main() {
  test('fresh install takes `head`, asks screens to reload, connects with '
      'cursor = head; ready → synced; a live event is applied, then the '
      'cursor stored', () async {
    final t = await started();
    expect(t.server.ticketCalls, 1);
    final sock = t.server.last!;
    expect(sock.sent.first, {
      'op': 'auth',
      'ticket': 'tk1',
      'cursor': '10240',
      'client': {'app': 'android', 'version': '1.7.0'},
    });
    expect(t.kinds<ReloadNote>(), [const ReloadNote('fresh')]);
    expect(t.kinds<SyncedNote>(), [const SyncedNote(0, LiveMode.ws)]);
    expect(
      t.server.stored,
      const StoredCursor(subject: 'm34', cursor: '10240'),
    );
    expect(t.client.status.phase, LivePhase.synced);
    expect(t.client.status.transport, LiveTransport.ws);
    expect(t.client.status.stretchPolls, isTrue);

    t.server.emit('chat.message.new', {'conversation_id': 3});
    await settle();
    expect(t.events.single.event.type, 'chat.message.new');
    expect(t.events.single.replay, isFalse);
    expect(t.server.stored?.cursor, '10241');
    expect(t.server.trace.sublist(t.server.trace.length - 2), [
      'apply:10241',
      'store:10241',
    ]);
  });

  test('resume from the stored cursor replays missed events in id order, '
      'then synced; no fresh reload', () async {
    final t = setup();
    t.server
      ..emit('task.upsert', {'task_id': 1, 'rev': 2})
      ..emit('task.upsert', {'task_id': 1, 'rev': 3})
      ..emit('chat.read', {'conversation_id': 3})
      ..stored = const StoredCursor(subject: 'm34', cursor: '10240');
    t.client.start();
    await settle();
    expect(t.server.last!.sent.first['cursor'], '10240');
    expect(t.events.map((n) => (n.event.id, n.replay)), [
      ('10241', true),
      ('10242', true),
      ('10243', true),
    ]);
    expect(t.kinds<SyncedNote>(), [const SyncedNote(3, LiveMode.ws)]);
    expect(t.kinds<ReloadNote>(), isEmpty);
    expect(t.server.trace, [
      'apply:10241',
      'store:10241',
      'apply:10242',
      'store:10242',
      'apply:10243',
      'store:10243',
    ]);
  });

  test('a cursor stored for another subject is not used', () async {
    final t = setup();
    t.server.stored = const StoredCursor(subject: 'm99', cursor: '5');
    t.client.start();
    await settle();
    expect(t.server.last!.sent.first['cursor'], '10240');
    expect(t.kinds<ReloadNote>(), hasLength(1));
  });

  test('duplicates are dropped by id; a lower id after a higher one is still '
      'applied; the cursor never goes back', () async {
    final t = await started();
    final f = {
      't': 'ev',
      'id': '10241',
      'cursor': '10241',
      'type': 'chat.message.new',
      'at': isoAt(t.server.clock.now),
      'data': {'n': 1},
    };
    t.server.last!
      ..push(f)
      ..push(f);
    await settle();
    expect(t.events, hasLength(1));
    t.server
      ..emit('task.upsert', {'task_id': 7, 'rev': 4}, id: 10245)
      ..emit('task.upsert', {'task_id': 8, 'rev': 1}, id: 10243);
    await settle();
    expect(t.events.map((n) => n.event.id), ['10241', '10245', '10243']);
    expect(t.server.stored?.cursor, '10245');
  });

  test('resync (cursor too old / unknown) → reload, keep the socket, store '
      "the server's cursor", () async {
    for (final (stored, reason) in [
      ('100', 'cursor_too_old'),
      ('99999', 'cursor_unknown'),
    ]) {
      final t = setup();
      t.server
        ..oldestKept = 5000
        ..stored = StoredCursor(subject: 'm34', cursor: stored);
      t.client.start();
      await settle();
      expect(t.kinds<ReloadNote>(), [ReloadNote(reason)]);
      expect(t.server.stored?.cursor, '10240');
      expect(t.client.status.phase, LivePhase.synced);
      expect(t.server.live(), hasLength(1));
    }
  });

  test('backoff after a drop (1 s at rand 0.5), then resume from the stored '
      'cursor', () async {
    final t = await started();
    t.server.emit('chat.message.new', {'n': 1});
    await settle();
    t.server.closeAll(1006);
    await settle();
    await advance(t.server, 750);
    expect(t.server.ticketCalls, 1);
    await advance(t.server, 250);
    expect(t.server.ticketCalls, 2);
    expect(t.server.last!.sent.first['cursor'], '10241');
  });

  test('1012 reconnects with 0–5 s jitter; 4429 backs off from 30 s', () async {
    final a = await started();
    a.server.closeAll(1012);
    await settle();
    await advance(a.server, 2250);
    expect(a.server.ticketCalls, 1);
    await advance(a.server, 250);
    expect(a.server.ticketCalls, 2);

    final b = await started();
    b.server.closeAll(4429);
    await settle();
    await advance(b.server, 29750, 1000);
    expect(b.server.ticketCalls, 1);
    await advance(b.server, 500);
    expect(b.server.ticketCalls, 2);
  });

  test('4401 → new ticket at once; a ticket 401 signs out with its code and '
      'stops for good', () async {
    final t = await started();
    t.server.closeAll(4401, 'signed_out');
    await settle();
    expect(t.server.ticketCalls, 2);
    expect(t.client.status.phase, LivePhase.synced);

    t.server.ticketQueue.add(
      const HttpFail(401, {'code': 'session_revoked', 'detail': 'x'}),
    );
    t.server.closeAll(4401, 'signed_out');
    await advance(t.server, 5000);
    expect(t.kinds<SignedOutNote>(), [const SignedOutNote('session_revoked')]);
    expect(t.client.status.phase, LivePhase.signedOut);
    final calls = t.server.ticketCalls;
    await advance(t.server, 3600000, 60000);
    expect(t.server.ticketCalls, calls);
    expect(t.server.clock.pending(), isEmpty);
  });

  test(
    '4403 → REST polling, config every 15 min, back on when enabled',
    () async {
      final t = await started();
      t.server
        ..enabled = false
        ..closeAll(4403, 'live_off');
      await settle();
      expect(t.client.status.phase, LivePhase.off);
      expect(t.client.status.transport, LiveTransport.rest);
      expect(t.client.status.stretchPolls, isFalse);
      expect(t.client.status.reason, 'live_off');
      await advance(t.server, 15 * 60000, 60000);
      expect(t.server.configCalls, 1);
      expect(t.server.ticketCalls, 1);
      t.server.enabled = true;
      await advance(t.server, 15 * 60000, 60000);
      expect(t.server.configCalls, 2);
      expect(t.server.ticketCalls, 2);
      expect(t.client.status.phase, LivePhase.synced);
    },
  );

  test('4426 and ticket 426 → update required, nothing more', () async {
    final a = await started();
    a.server.closeAll(4426, 'update_required');
    await advance(a.server, 60000, 5000);
    expect(a.client.status.phase, LivePhase.updateRequired);
    expect(a.kinds<UpdateRequiredNote>(), hasLength(1));
    expect(a.server.ticketCalls, 1);

    final b = setup();
    const body = {'code': 'update_required', 'min_version': '1.7.2'};
    b.server.ticketQueue.add(const HttpFail(426, body));
    b.client.start();
    await settle();
    expect(b.kinds<UpdateRequiredNote>().single.info, body);
  });

  test('4409 (replaced) → no reconnect on a timer or on wake; one new '
      'ticket when the app comes to the foreground', () async {
    final t = await started();
    t.server.closeAll(4409, 'replaced');
    await settle();
    expect(t.client.status.phase, LivePhase.replaced);
    await advance(t.server, 3600000, 60000);
    expect(t.server.ticketCalls, 1);
    t.client.wake();
    await settle();
    expect(t.server.ticketCalls, 1);
    t.client.visible();
    await settle();
    expect(t.server.ticketCalls, 2);
    expect(t.client.status.phase, LivePhase.synced);
  });

  test('ticket 403 consent_required → no retry loop; after the member '
      'accepts, a new ticket', () async {
    final t = setup();
    t.server.ticketQueue.add(const HttpFail(403, {'code': 'consent_required'}));
    t.client.start();
    await settle();
    expect(t.kinds<ConsentRequiredNote>(), hasLength(1));
    await advance(t.server, 3600000, 60000);
    expect(t.server.ticketCalls, 1);
    t.client.consentAccepted();
    await settle();
    expect(t.server.ticketCalls, 2);
    expect(t.client.status.phase, LivePhase.synced);
  });

  test('ticket 429 waits retry_after; 3 ticket failures → polls back to '
      "today's intervals, retries go on", () async {
    final a = setup();
    a.server.ticketQueue.add(const HttpFail(429, {'retry_after': 7}));
    a.client.start();
    await settle();
    await advance(a.server, 6750);
    expect(a.server.ticketCalls, 1);
    await advance(a.server, 250);
    expect(a.server.ticketCalls, 2);

    final b = await started();
    expect(b.client.status.stretchPolls, isTrue);
    b.server.ticketQueue.addAll(const [
      HttpFail(0),
      HttpFail(502),
      HttpFail(0),
    ]);
    b.client.wake();
    await settle();
    await advance(b.server, 3000);
    expect(b.server.ticketCalls, 4);
    expect(b.client.status.stretchPolls, isFalse);
    await advance(b.server, 4000);
    expect(b.server.ticketCalls, 5);
    expect(b.client.status.phase, LivePhase.synced);
    expect(b.client.status.stretchPolls, isTrue);
  });

  test('socket down → polls stay stretched for 20 s, then back; restored '
      'when the long-poll answers', () async {
    final t = await started();
    t.server
      ..failNextSockets = 50
      ..closeAll(1006);
    await settle();
    expect(t.client.status.transport, LiveTransport.rest);
    expect(t.client.status.stretchPolls, isTrue);
    await advance(t.server, 19750);
    expect(t.client.status.stretchPolls, isTrue);
    await advance(t.server, 250);
    expect(t.client.status.stretchPolls, isFalse);
    expect(t.client.status.phase, LivePhase.polling);
    await advance(t.server, 15000, 1000);
    expect(t.client.status.transport, LiveTransport.poll);
    expect(t.client.status.stretchPolls, isTrue);
  });

  test('3 failed socket opens within 2 min → long-poll (same cursor), '
      'events over poll, socket tried again after 10 min', () async {
    final t = setup();
    t.server.failNextSockets = 3;
    t.client.start();
    await settle();
    await advance(t.server, 3000);
    expect(t.server.sockets, hasLength(3));
    expect(t.server.pollCalls, hasLength(1));
    expect(t.server.pollCalls.first.after, '10240');
    expect(t.server.pollCalls.first.url, 'https://fake.test/live/poll');
    expect(t.client.status.phase, LivePhase.polling);
    expect(t.client.status.transport, LiveTransport.rest);

    t.server.emit('chat.message.new', {'n': 1});
    await settle();
    expect(t.events.map((n) => n.event.id), ['10241']);
    expect(t.kinds<SyncedNote>(), [const SyncedNote(1, LiveMode.poll)]);
    expect(t.client.status.transport, LiveTransport.poll);
    expect(t.server.stored?.cursor, '10241');
    await advance(t.server, 1000);
    expect(t.server.pollCalls, hasLength(2));
    expect(t.server.pollCalls[1].after, '10241');
    expect(t.server.pollCalls[1].ticket, isNot(t.server.pollCalls[0].ticket));

    await advance(t.server, 10 * 60000, 5000);
    expect(t.server.sockets, hasLength(4));
    expect(t.client.status.phase, LivePhase.synced);
  });

  test('ticket transport poll → long-poll from the start; poll 401 takes a '
      'new ticket; long-poll resync → reload', () async {
    final t = await started(transport: 'poll');
    expect(t.server.sockets, isEmpty);
    expect(t.server.pollCalls, hasLength(1));
    t.server.pollQueue.add(const HttpFail(401, {'code': 'ticket'}));
    await advance(t.server, 25000, 1000);
    await advance(t.server, 1000);
    expect(t.server.ticketCalls, greaterThanOrEqualTo(2));
    expect(t.server.sockets, isEmpty);
    expect(t.client.status.phase, LivePhase.polling);

    final r = setup(transport: 'poll');
    r.server
      ..oldestKept = 5000
      ..stored = const StoredCursor(subject: 'm34', cursor: '100');
    r.client.start();
    await settle();
    expect(r.kinds<ReloadNote>(), [const ReloadNote('cursor_too_old')]);
    expect(r.server.stored?.cursor, '10240');
  });

  test('no frame for 45 s → ping; a pong keeps the socket; heartbeats keep '
      'it quiet; no pong in 10 s → reconnect', () async {
    final t = await started();
    final sock = t.server.last!;
    await advance(t.server, 44750, 1000);
    expect(sock.sent.where((f) => f['op'] == 'ping'), isEmpty);
    await advance(t.server, 250);
    expect(sock.sent.last, {'op': 'ping', 'n': 1});
    await advance(t.server, 15000, 1000);
    expect(sock.closed, isFalse);

    final pings = sock.sent.where((f) => f['op'] == 'ping').length;
    for (var i = 0; i < 4; i++) {
      await advance(t.server, 25000, 1000);
      t.server.heartbeat();
      await settle();
    }
    expect(sock.sent.where((f) => f['op'] == 'ping').length, pings);

    t.server.answerPings = false;
    await advance(t.server, 45000, 1000);
    expect(sock.sent.last['op'], 'ping');
    await advance(t.server, 10000, 1000);
    expect(sock.closed, isTrue);
    expect(sock.closedBy, 'client');
    await advance(t.server, 2000);
    expect(t.server.ticketCalls, 2);
    expect(t.server.live(), hasLength(1));
  });

  test('`hb` moves a quiet subject\'s cursor and the server clock; Undo '
      'counts down from server time', () async {
    final t = setup();
    t.server.serverOffsetMs = 120000;
    t.client.start();
    await settle();
    t.server
      ..emit('chat.message.new', <String, Object?>{}, forSubject: 'm99')
      ..heartbeat();
    await settle();
    expect(t.server.stored?.cursor, '10241');
    expect(t.events, isEmpty);
    final until = isoAt(t.server.clock.now + 120000 + 200000);
    expect(undoSecondsLeft(until, t.client.clock, t.server.clock.now), 200);
    expect(((t.client.serverNow() - t.server.clock.now) / 1000).round(), 120);
    await advance(t.server, 50000, 5000);
    expect(undoSecondsLeft(until, t.client.clock, t.server.clock.now), 150);
  });

  test('typing frames out (one `on` per room per 2 s) and in', () async {
    final t = await started();
    final sock = t.server.last!;
    t.client
      ..typing('g12', on: true)
      ..typing('g12', on: true)
      ..typing('a7', on: true);
    await advance(t.server, 2000);
    t.client
      ..typing('g12', on: true)
      ..typing('g12', on: false);
    await settle();
    expect(sock.sent.where((f) => f['op'] == 'typing'), [
      {'op': 'typing', 'room': 'g12', 'state': 'on'},
      {'op': 'typing', 'room': 'a7', 'state': 'on'},
      {'op': 'typing', 'room': 'g12', 'state': 'on'},
      {'op': 'typing', 'room': 'g12', 'state': 'off'},
    ]);
    sock
      ..push({
        't': 'typing',
        'room': 'g12',
        'by': {'kind': 'member', 'member_id': 7, 'name': 'Karan'},
        'state': 'on',
        'expires_in': 6,
      })
      ..push({'t': 'error', 'code': 'bad_room', 'detail': 'no'});
    await settle();
    expect(t.kinds<TypingNote>(), [
      const TypingNote(
        room: 'g12',
        by: TypingBy(kind: 'member', memberId: 7, name: 'Karan'),
        on: true,
        expiresIn: 6,
      ),
    ]);
    expect(t.kinds<ServerErrorNote>(), [
      const ServerErrorNote('bad_room', 'no'),
    ]);
  });

  test('wake reconnects at once (waiting or connected) and resumes from the '
      'cursor', () async {
    final t = await started();
    t.server.emit('chat.message.new', <String, Object?>{});
    await settle();
    t.client.wake();
    await settle();
    expect(t.server.ticketCalls, 2);
    expect(t.server.sockets.first.closed, isTrue);
    expect(t.server.last!.sent.first['cursor'], '10241');
    t.server.closeAll(1006);
    await settle();
    expect(t.client.status.phase, LivePhase.waiting);
    t.client.wake();
    await settle();
    expect(t.server.ticketCalls, 3);
  });

  test('stop closes the socket, clears timers and ignores late answers; '
      'start again works (app pause / resume)', () async {
    final t = await started();
    t.client.stop();
    await settle();
    expect(t.server.sockets.first.closed, isTrue);
    expect(t.server.clock.pending(), isEmpty);
    expect(t.client.status.phase, LivePhase.idle);
    t.server.emit('chat.message.new', <String, Object?>{});
    t.client.start();
    await settle();
    expect(t.client.status.phase, LivePhase.synced);
    expect(t.server.last!.sent.first['cursor'], '10240');
    expect(t.events.single.replay, isTrue, reason: 'missed while paused');

    final u = setup();
    u.client
      ..start()
      ..stop();
    await settle();
    expect(u.server.ticketCalls, 1);
    expect(u.server.sockets, isEmpty);
    expect(u.client.status.phase, LivePhase.idle);
    expect(u.server.clock.pending(), isEmpty);
  });

  test('a throw while running an effect never leaves the machine with no '
      'timer', () async {
    final server = FakeLiveServer(transport: 'poll');
    final errors = <Object>[];
    final c = LiveClient(
      _ThrowingPoll(server.deps()),
      info,
      onInternalError: (e, _) => errors.add(e),
    )..start();
    await settle();
    expect(c.status.phase, LivePhase.waiting);
    expect(c.status.reason, 'client_error');
    expect(server.clock.pending(), isNotEmpty);
    expect(errors, hasLength(1));
    await advance(server, 1500);
    expect(server.ticketCalls, 2);
    expect(c.status.phase, LivePhase.polling);
  });

  test('a listener that throws does not stop the channel', () async {
    final t = setup();
    final errors = <Object>[];
    final c = LiveClient(
      t.server.deps(),
      info,
      onInternalError: (e, _) => errors.add(e),
    );
    final seen = <LiveNote>[];
    c
      ..on((_) => throw StateError('screen bug'))
      ..on(seen.add)
      ..start();
    await settle();
    expect(c.status.phase, LivePhase.synced);
    expect(seen, isNotEmpty);
    expect(errors, isNotEmpty);
  });

  test('4403, then the session is revoked: the config recheck signs out and '
      'stops', () async {
    final t = await started();
    t.server
      ..enabled = false
      ..closeAll(4403, 'live_off');
    await settle();
    t.server.configQueue.add(const HttpFail(401, {'code': 'session_revoked'}));
    await advance(t.server, 15 * 60000, 60000);
    expect(t.client.status.phase, LivePhase.signedOut);
    expect(t.kinds<SignedOutNote>(), [const SignedOutNote('session_revoked')]);
    expect(t.server.clock.pending(), isEmpty);
  });
}

final class _ThrowingPoll implements LiveDeps {
  _ThrowingPoll(this._inner);
  final LiveDeps _inner;
  int _throwsLeft = 1;

  @override
  Future<HttpResult> poll(
    String url,
    String ticket,
    String? after,
    LiveAbort abort,
  ) {
    if (_throwsLeft > 0) {
      _throwsLeft -= 1;
      throw const FormatException('Invalid URL');
    }
    return _inner.poll(url, ticket, after, abort);
  }

  @override
  Future<HttpResult> requestTicket() => _inner.requestTicket();
  @override
  Future<HttpResult> requestConfig() => _inner.requestConfig();
  @override
  LiveSocket openSocket(String url, LiveSocketHandlers handlers) =>
      _inner.openSocket(url, handlers);
  @override
  StoredCursor? loadCursor() => _inner.loadCursor();
  @override
  void saveCursor(StoredCursor value) => _inner.saveCursor(value);
  @override
  Object setTimer(void Function() fn, int ms) => _inner.setTimer(fn, ms);
  @override
  void clearTimer(Object handle) => _inner.clearTimer(handle);
  @override
  int now() => _inner.now();
  @override
  double random() => _inner.random();
}
