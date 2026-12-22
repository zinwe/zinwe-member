// Live channel (MB4): the pure machine, ids and which-copy-wins rules.
// A port of the web client's tests (zinwe-frontend tests/v17-live.test.ts)
// against `_v2/contracts/core.md` §3, §7.3.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_core/testing.dart';
import 'package:zinwe_core/zinwe_core.dart';

const client = LiveClientInfo(app: 'android', version: '1.7.0');

StepResult run(
  LiveState s,
  LiveInput input, [
  int now = 0,
  double rand = 0.5,
]) => step(s, input, StepContext(now: now, rand: rand));

HttpOk on([Map<String, Object?> over = const {}]) => HttpOk({
  'enabled': true,
  'transport': 'ws',
  'ticket': 'tk',
  'expires_in': 60,
  'ws_url': 'wss://x/live/ws',
  'poll_url': 'https://x/live/poll',
  'head': '100',
  'heartbeat_s': 25,
  'subject': 'm1',
  ...over,
});

HttpOk goodPoll([Map<String, Object?> over = const {}]) => HttpOk({
  'events': <Object?>[],
  'cursor': '100',
  'server_time': isoAt(0),
  'next_ticket': 'tk-next',
  ...over,
});

int? timerOf(List<LiveEffect> fx, LiveTimer name) {
  for (final e in fx) {
    if (e is SetTimerEffect && e.name == name) return e.ms;
  }
  return null;
}

T? effectOf<T extends LiveEffect>(List<LiveEffect> fx) =>
    fx.whereType<T>().firstOrNull;

List<LiveNote> notesOf(List<LiveEffect> fx) =>
    fx.whereType<NotifyEffect>().map((n) => n.note).toList();

String frame(Map<String, Object?> f) => jsonEncode(f);

/// Drive the machine from [state] to a `ready` socket.
LiveState connect(LiveState state, [int now = 0]) {
  var r = run(
    state,
    state.phase == LivePhase.idle
        ? const StartInput()
        : const TimerInput(LiveTimer.retry),
    now,
  );
  final t = effectOf<FetchTicketEffect>(r.effects)!;
  r = run(r.state, TicketResultInput(t.gen, on()), now);
  final o = effectOf<OpenSocketEffect>(r.effects)!;
  r = run(r.state, SocketOpenInput(o.gen), now);
  r = run(
    r.state,
    SocketMessageInput(
      o.gen,
      frame({
        't': 'ready',
        'subject': 'm1',
        'cursor': '100',
        'heartbeat_s': 25,
        'server_time': isoAt(now),
      }),
    ),
    now,
  );
  return r.state;
}

StepResult afterTicket(HttpResult result, {LiveState? state, int now = 0}) {
  final r0 = run(state ?? LiveState(client), const StartInput(), now);
  final t = effectOf<FetchTicketEffect>(r0.effects)!;
  return run(r0.state, TicketResultInput(t.gen, result), now);
}

/// Off → the 15-min recheck fires → config answers [result].
StepResult offThenConfig(HttpResult result) {
  final off = afterTicket(
    const HttpOk({'enabled': false, 'reason': 'company_off', 'recheck_s': 900}),
  );
  expect(off.state.phase, LivePhase.off);
  final r1 = run(off.state, const TimerInput(LiveTimer.recheck), 900000);
  final f = effectOf<FetchConfigEffect>(r1.effects)!;
  return run(r1.state, ConfigResultInput(f.gen, result), 900100);
}

void main() {
  test('ids: digit strings compare by value (past 2^53), cursors only move '
      'forward, the id window keeps the last 500', () {
    expect(cmpId('9', '10'), -1);
    expect(cmpId('10240', '10240'), 0);
    expect(cmpId('90071992547409930', '90071992547409929'), 1);
    expect(cmpId('007', '7'), 0);
    expect(maxCursor(null, '5'), '5');
    expect(maxCursor('12', '9'), '12');
    var seen = <String>[];
    for (var i = 1; i <= dedupeSize + 1; i++) {
      seen = remember(seen, '$i');
    }
    expect(seen, hasLength(dedupeSize));
    expect(seen.contains('1'), isFalse);
    expect(seen.contains('2'), isTrue);
    expect(identical(remember(seen, '300'), seen), isTrue);
  });

  test('step never changes its input state; ticket → socket → auth frame '
      'with the cursor and the android client', () {
    final s0 = LiveState(client);
    final r1 = run(
      s0,
      const StartInput(StoredCursor(subject: 'm1', cursor: '90')),
    );
    expect(s0.phase, LivePhase.idle);
    expect(s0.gen, 0);
    expect(r1.state.phase, LivePhase.ticketing);
    final t = effectOf<FetchTicketEffect>(r1.effects)!;
    final r2 = run(r1.state, TicketResultInput(t.gen, on()));
    expect(r1.state.phase, LivePhase.ticketing);
    expect(r2.state.phase, LivePhase.connecting);
    expect(r2.state.cursor, '90', reason: 'same subject keeps the cursor');
    final o = effectOf<OpenSocketEffect>(r2.effects)!;
    expect(o.url, 'wss://x/live/ws');
    final r3 = run(r2.state, SocketOpenInput(o.gen));
    expect(effectOf<SendEffect>(r3.effects)!.frame, {
      'op': 'auth',
      'ticket': 'tk',
      'cursor': '90',
      'client': {'app': 'android', 'version': '1.7.0'},
    });
    expect(r3.state.wsTicket, isNull, reason: 'single use');
    final stale = run(r3.state, SocketCloseInput(o.gen + 99, 1006));
    expect(stale.state.phase, LivePhase.connecting);
    expect(stale.effects, isEmpty);
  });

  test('backoff 1, 2, 4, 8, 16, 30, 30 s with ±30 % jitter; reset after '
      '60 s connected', () {
    expect(backoffMs(0, 0), 700);
    expect(backoffMs(0, 0.5), 1000);
    expect(backoffMs(0, 0.999999), 1300);
    expect(backoffMs(5, 0.5), 30000);
    expect(backoffMs(12, 0.5), 30000);
    expect(backoffMs(3, 1 - 1e-9), 10400);

    var s = LiveState(client);
    final delays = <int?>[];
    for (var i = 0; i < 7; i++) {
      s = connect(s);
      final r = run(s, SocketCloseInput(s.sockGen, 1006));
      expect(r.state.phase, LivePhase.waiting);
      delays.add(timerOf(r.effects, LiveTimer.retry));
      s = r.state;
    }
    expect(delays, [1000, 2000, 4000, 8000, 16000, 30000, 30000]);
    s = connect(s);
    s = run(s, const TimerInput(LiveTimer.stable)).state;
    final r = run(s, SocketCloseInput(s.sockGen, 1006));
    expect(timerOf(r.effects, LiveTimer.retry), 1000);
  });

  test('status says when REST polls may stretch to 5 min (§7.3)', () {
    final s = connect(LiveState(client));
    expect(statusOf(s).transport, LiveTransport.ws);
    final synced = run(
      s,
      SocketMessageInput(
        s.sockGen,
        frame({'t': 'synced', 'cursor': '100', 'replayed': 0}),
      ),
    ).state;
    expect(statusOf(synced).stretchPolls, isTrue);
    expect(pollIntervalMs(15000, stretchPolls: true), stretchedPollMs);
    expect(pollIntervalMs(15000, stretchPolls: false), 15000);
    expect(pollIntervalMs(600000, stretchPolls: true), 600000);
  });

  test('cursors and ids that arrive as numbers are read as digit strings; '
      'junk is ignored', () {
    expect(toCursor('10240'), '10240');
    expect(toCursor(10240), '10240');
    expect(toCursor(''), isNull);
    expect(toCursor(null), isNull);
    expect(toCursor(<String, Object?>{}), isNull);
    expect(toCursor(-1), isNull);

    final s = connect(LiveState(client));
    final r = run(
      s,
      SocketMessageInput(
        s.sockGen,
        frame({
          't': 'ev',
          'id': 101,
          'cursor': 101,
          'type': 'chat.read',
          'at': '2026-12-10T09:30:00Z',
          'data': <String, Object?>{},
        }),
      ),
    );
    final n = notesOf(r.effects).single as EventNote;
    expect(n.event.id, '101');
    expect(r.state.cursor, '101');
    final hb = run(
      r.state,
      SocketMessageInput(
        s.sockGen,
        frame({
          't': 'hb',
          'cursor': 105,
          'server_time': '2026-12-10T09:30:25Z',
        }),
      ),
    );
    expect(hb.state.cursor, '105');
    expect(
      notesOf(run(hb.state, SocketMessageInput(s.sockGen, 'nope')).effects),
      isEmpty,
    );
    expect(
      notesOf(run(hb.state, SocketMessageInput(s.sockGen, '[1]')).effects),
      isEmpty,
    );
  });

  test('an event with no id is still applied, twice if sent twice', () {
    final s = connect(LiveState(client));
    final f = frame({
      't': 'ev',
      'cursor': '100',
      'type': 'feed.changed',
      'at': '2026-12-10T09:30:00Z',
      'data': {
        'kinds': ['alert'],
      },
    });
    final r1 = run(s, SocketMessageInput(s.sockGen, f));
    final r2 = run(r1.state, SocketMessageInput(s.sockGen, f));
    expect(notesOf(r1.effects), hasLength(1));
    expect(notesOf(r2.effects), hasLength(1));
    expect(r2.state.seen, isEmpty);
  });

  test('foreground after a quiet spell → ping now; no pong in 10 s → '
      'reconnect', () {
    final s = connect(LiveState(client));
    expect(run(s, const VisibleInput(), 30000).effects, isEmpty);
    final later = run(s, const VisibleInput(), 50000);
    expect(effectOf<SendEffect>(later.effects)!.frame, {'op': 'ping', 'n': 1});
    expect(timerOf(later.effects, LiveTimer.pong), 10000);
    expect(run(later.state, const VisibleInput(), 51000).effects, isEmpty);
    final alive = run(
      later.state,
      SocketMessageInput(s.sockGen, frame({'t': 'pong', 'n': 1})),
      50100,
    );
    expect(alive.state.awaitingPong, isFalse);
    expect(
      run(alive.state, const TimerInput(LiveTimer.pong), 60000).state.phase,
      LivePhase.replaying,
    );
    final dead = run(later.state, const TimerInput(LiveTimer.pong), 60000);
    expect(dead.state.phase, LivePhase.waiting);
    expect(effectOf<CloseSocketEffect>(dead.effects), isNotNull);
    expect(timerOf(dead.effects, LiveTimer.retry), 1000);
  });

  test('a 200 ticket body that is not a ticket answer is a failed call '
      '(backoff, 3 → REST), never a crash', () {
    final bad = <Object?>[
      null,
      '<!doctype html>',
      <Object?>[],
      {'enabled': 'yes'},
      {
        'enabled': true,
        'transport': 'ws',
        'ws_url': 'wss://x/live/ws',
        'poll_url': 'https://x/live/poll',
        'subject': 'm1',
      },
      {
        'enabled': true,
        'transport': 'ws',
        'ticket': 'tk',
        'poll_url': 'https://x/live/poll',
        'subject': 'm1',
      },
      {
        'enabled': true,
        'transport': 'poll',
        'ticket': 'tk',
        'ws_url': 'wss://x/live/ws',
        'subject': 'm1',
      },
      {
        'enabled': true,
        'transport': 'ws',
        'ticket': 'tk',
        'ws_url': 'wss://x/live/ws',
        'poll_url': 'https://x/live/poll',
      },
    ];
    for (final body in bad) {
      final r = afterTicket(HttpOk(body));
      expect(r.state.phase, LivePhase.waiting, reason: '$body');
      expect(r.state.reason, 'ticket_bad_answer');
      expect(r.state.ticketFailures, 1);
      expect(timerOf(r.effects, LiveTimer.retry), 1000);
      expect(effectOf<OpenSocketEffect>(r.effects), isNull);
      expect(effectOf<PollEffect>(r.effects), isNull);
    }
    var s = connect(LiveState(client));
    s = run(
      s,
      SocketMessageInput(
        s.sockGen,
        frame({'t': 'synced', 'cursor': '100', 'replayed': 0}),
      ),
    ).state;
    expect(s.stretch, isTrue);
    s = run(s, SocketCloseInput(s.sockGen, 1006)).state;
    for (var i = 0; i < 3; i++) {
      final r1 = run(s, const TimerInput(LiveTimer.retry));
      final t = effectOf<FetchTicketEffect>(r1.effects)!;
      final r2 = run(r1.state, TicketResultInput(t.gen, const HttpOk(null)));
      expect(timerOf(r2.effects, LiveTimer.retry), isNotNull);
      s = r2.state;
    }
    expect(s.stretch, isFalse);
    final off = afterTicket(
      const HttpOk({'enabled': false, 'reason': 7, 'recheck_s': 'x'}),
    );
    expect(off.state.phase, LivePhase.off);
    expect(off.state.reason, 'live_off');
    expect(timerOf(off.effects, LiveTimer.recheck), 15 * 60000);
  });

  test('a 200 long-poll answer that is not an object is a failed poll '
      '(backoff, new ticket); junk inside a good answer is skipped', () {
    for (final body in <Object?>[null, '<html>', 1]) {
      var r = afterTicket(on({'transport': 'poll'}));
      final p = effectOf<PollEffect>(r.effects)!;
      r = run(r.state, PollResultInput(p.gen, goodPoll()), 500);
      expect(statusOf(r.state).transport, LiveTransport.poll);
      expect(r.state.stretch, isTrue);
      final next = run(r.state, const TimerInput(LiveTimer.pollNext), 1000);
      final p2 = effectOf<PollEffect>(next.effects)!;
      final after = run(
        next.state,
        PollResultInput(p2.gen, HttpOk(body)),
        1200,
      );
      expect(after.state.phase, LivePhase.waiting);
      expect(after.state.reason, 'poll_bad_answer');
      expect(after.state.pollTicket, isNull);
      expect(timerOf(after.effects, LiveTimer.retry), 1000);
      expect(timerOf(after.effects, LiveTimer.grace), 20000);
    }
    var r = afterTicket(on({'transport': 'poll'}));
    final p = effectOf<PollEffect>(r.effects)!;
    r = run(
      r.state,
      PollResultInput(
        p.gen,
        goodPoll({
          'events': [
            null,
            5,
            {
              'id': '101',
              'type': 'x',
              'at': isoAt(0),
              'data': <String, Object?>{},
            },
          ],
          'cursor': '101',
          'next_ticket': 9,
        }),
      ),
    );
    expect(notesOf(r.effects).whereType<EventNote>(), hasLength(1));
    expect(r.state.pollTicket, 'tk');
    expect(r.state.cursor, '101');
  });

  test('config answering 200 null or junk → recheck again, no throw', () {
    final off = afterTicket(
      const HttpOk({
        'enabled': false,
        'reason': 'company_off',
        'recheck_s': 60,
      }),
    );
    final r1 = run(off.state, const TimerInput(LiveTimer.recheck));
    final f = effectOf<FetchConfigEffect>(r1.effects)!;
    for (final body in <Object?>[null, 'x']) {
      final r2 = run(r1.state, ConfigResultInput(f.gen, HttpOk(body)));
      expect(r2.state.phase, LivePhase.off);
      expect(timerOf(r2.effects, LiveTimer.recheck), 15 * 60000);
    }
  });

  test('fault recovers every running phase with a backoff ticket; idle, '
      'terminal and replaced stay put', () {
    final s = connect(LiveState(client));
    final r = run(s, const FaultInput());
    expect(r.state.phase, LivePhase.waiting);
    expect(r.state.reason, 'client_error');
    expect(effectOf<CloseSocketEffect>(r.effects), isNotNull);
    expect(timerOf(r.effects, LiveTimer.retry), 1000);
    expect(run(LiveState(client), const FaultInput()).effects, isEmpty);
    final off = afterTicket(const HttpOk({'enabled': false, 'reason': 'plan'}));
    expect(
      timerOf(run(off.state, const FaultInput()).effects, LiveTimer.recheck),
      15 * 60000,
    );
    final out = afterTicket(const HttpFail(401, {'code': 'session_revoked'}));
    expect(run(out.state, const FaultInput()).effects, isEmpty);
  });

  test('long-poll 401 → new ticket at once the first time, then 2 s, 4 s; '
      'a good poll resets it', () {
    var r = afterTicket(on({'transport': 'poll'}));
    final waits = <int?>[];
    var now = 0;
    for (var i = 0; i < 3; i++) {
      final p = effectOf<PollEffect>(r.effects)!;
      r = run(
        r.state,
        PollResultInput(p.gen, const HttpFail(401, {'code': 'ticket'})),
        now,
      );
      final immediate = effectOf<FetchTicketEffect>(r.effects);
      waits.add(immediate != null ? 0 : timerOf(r.effects, LiveTimer.retry));
      if (immediate == null) {
        now += timerOf(r.effects, LiveTimer.retry) ?? 0;
        r = run(r.state, const TimerInput(LiveTimer.retry), now);
      }
      final t = effectOf<FetchTicketEffect>(r.effects)!;
      r = run(
        r.state,
        TicketResultInput(t.gen, on({'transport': 'poll'})),
        now,
      );
    }
    expect(waits, [0, 2000, 4000]);
    final p = effectOf<PollEffect>(r.effects)!;
    r = run(r.state, PollResultInput(p.gen, goodPoll()), now);
    expect(r.state.attempt, 0);
    r = run(r.state, const TimerInput(LiveTimer.pollNext), now + 1000);
    final p2 = effectOf<PollEffect>(r.effects)!;
    r = run(r.state, PollResultInput(p2.gen, const HttpFail(401)), now + 1000);
    expect(effectOf<FetchTicketEffect>(r.effects), isNotNull);
  });

  test('ticket transport poll → a fresh ticket every 10 min (no probe), the '
      'answer decides', () {
    var r = afterTicket(on({'transport': 'poll'}));
    expect(r.state.phase, LivePhase.polling);
    expect(r.state.pollByServer, isTrue);
    expect(timerOf(r.effects, LiveTimer.wsRetry), 10 * 60000);
    final p = effectOf<PollEffect>(r.effects)!;
    r = run(r.state, PollResultInput(p.gen, const HttpFail(401)));
    final t = effectOf<FetchTicketEffect>(r.effects)!;
    r = run(r.state, TicketResultInput(t.gen, on({'transport': 'poll'})));
    expect(timerOf(r.effects, LiveTimer.wsRetry), isNull);
    r = run(r.state, const TimerInput(LiveTimer.wsRetry), 600000);
    expect(effectOf<AbortPollEffect>(r.effects), isNotNull);
    final t2 = effectOf<FetchTicketEffect>(r.effects)!;
    expect(r.state.wsProbe, isFalse);
    expect(r.state.mode, LiveMode.ws);
    final again = run(
      r.state,
      TicketResultInput(t2.gen, on({'transport': 'poll'})),
      600000,
    );
    expect(again.state.phase, LivePhase.polling);
    expect(timerOf(again.effects, LiveTimer.wsRetry), 10 * 60000);
    final ws = run(r.state, TicketResultInput(t2.gen, on()), 600000);
    expect(ws.state.phase, LivePhase.connecting);
    expect(ws.state.pollByServer, isFalse);
    final ladder = connect(LiveState(client)).copy()
      ..mode = LiveMode.poll
      ..phase = LivePhase.polling
      ..pollGen = 0;
    expect(
      run(ladder, const TimerInput(LiveTimer.wsRetry)).state.wsProbe,
      isTrue,
    );
  });

  test('a closing code wins when the close itself arrives as 1005 / 1006', () {
    StepResult closeAfter(int closingCode, String reason, int closeCode) {
      var s = connect(LiveState(client));
      s = run(
        s,
        SocketMessageInput(
          s.sockGen,
          frame({'t': 'synced', 'cursor': '100', 'replayed': 0}),
        ),
      ).state;
      s = run(
        s,
        SocketMessageInput(
          s.sockGen,
          frame({'t': 'closing', 'code': closingCode, 'reason': reason}),
        ),
      ).state;
      return run(s, SocketCloseInput(s.sockGen, closeCode));
    }

    final replaced = closeAfter(4409, 'replaced', 1006);
    expect(replaced.state.phase, LivePhase.replaced);
    expect(timerOf(replaced.effects, LiveTimer.retry), isNull);
    expect(closeAfter(4403, 'live_off', 1006).state.phase, LivePhase.off);
    expect(
      effectOf<FetchTicketEffect>(closeAfter(4401, 'signed_out', 1005).effects),
      isNotNull,
    );
    expect(closeAfter(4409, 'replaced', 1012).state.phase, LivePhase.waiting);
    var s = connect(LiveState(client));
    s = run(s, SocketCloseInput(s.sockGen, 1006)).state;
    expect(s.phase, LivePhase.waiting);
  });

  test('visible / wake keep a rate-limit wait (ticket 429 retry_after, '
      '4429); ordinary backoff still skips', () {
    final limited = afterTicket(
      const HttpFail(429, {'retry_after': 30}),
      now: 1000,
    );
    expect(limited.state.phase, LivePhase.waiting);
    expect(timerOf(limited.effects, LiveTimer.retry), 30000);
    for (final input in const [VisibleInput(), WakeInput()]) {
      expect(
        effectOf<FetchTicketEffect>(run(limited.state, input, 20000).effects),
        isNull,
      );
      expect(
        effectOf<FetchTicketEffect>(run(limited.state, input, 31000).effects),
        isNotNull,
      );
    }
    var s = connect(LiveState(client));
    final tooMany = run(s, SocketCloseInput(s.sockGen, 4429));
    expect(timerOf(tooMany.effects, LiveTimer.retry), 30000);
    expect(
      effectOf<FetchTicketEffect>(
        run(tooMany.state, const VisibleInput(), 10000).effects,
      ),
      isNull,
    );
    s = connect(LiveState(client));
    final drop = run(s, SocketCloseInput(s.sockGen, 1006));
    expect(
      effectOf<FetchTicketEffect>(
        run(drop.state, const VisibleInput(), 100).effects,
      ),
      isNotNull,
    );
  });

  test('ticket and config read a refusal by one rule: only 401 or a session '
      'code signs out', () {
    const cases = <(int, String?, LivePhase)>[
      (401, 'session_revoked', LivePhase.signedOut),
      (401, null, LivePhase.signedOut),
      (403, 'session_expired', LivePhase.signedOut),
      (403, 'app_access_off', LivePhase.signedOut),
      (403, 'member_inactive', LivePhase.signedOut),
      (403, 'not_authenticated', LivePhase.signedOut),
      (403, 'consent_required', LivePhase.consentRequired),
      (403, 'live_off', LivePhase.off),
      (403, 'plan_no_app', LivePhase.off),
      (403, null, LivePhase.off),
      (426, 'update_required', LivePhase.updateRequired),
    ];
    for (final (status, code, phase) in cases) {
      final result = HttpFail(
        status,
        code == null ? null : {'code': code, 'detail': 'x'},
      );
      final byTicket = afterTicket(result);
      final byConfig = offThenConfig(result);
      expect(byTicket.state.phase, phase, reason: 'ticket $status $code');
      expect(byConfig.state.phase, phase, reason: 'config $status $code');
      bool signedOut(List<LiveEffect> fx) =>
          notesOf(fx).any((n) => n is SignedOutNote);
      expect(signedOut(byTicket.effects), phase == LivePhase.signedOut);
      expect(signedOut(byConfig.effects), phase == LivePhase.signedOut);
      if (phase == LivePhase.off) {
        for (final r in [byTicket, byConfig]) {
          expect(r.state.reason, code ?? 'live_off');
          expect(timerOf(r.effects, LiveTimer.recheck), 15 * 60000);
          expect(statusOf(r.state).transport, LiveTransport.rest);
        }
      }
      if (phase == LivePhase.signedOut) {
        expect(timerOf(byConfig.effects, LiveTimer.recheck), isNull);
      }
    }
    final consent = offThenConfig(
      const HttpFail(403, {'code': 'consent_required'}),
    );
    expect(
      effectOf<FetchTicketEffect>(
        run(consent.state, const ConsentAcceptedInput()).effects,
      ),
      isNotNull,
    );
    for (final status in [0, 500, 502, 429]) {
      final r = offThenConfig(HttpFail(status));
      expect(r.state.phase, LivePhase.off, reason: '$status');
      expect(r.state.reason, 'company_off');
      expect(timerOf(r.effects, LiveTimer.recheck), 15 * 60000);
    }
    final plan = offThenConfig(
      const HttpOk({'enabled': false, 'reason': 'plan', 'recheck_s': 600}),
    );
    expect(plan.state.reason, 'plan');
    expect(timerOf(plan.effects, LiveTimer.recheck), 600000);
  });

  test('typing: one `on` per room per 2 s, `off` always; history cleared '
      'on reconnect, wake and stop', () {
    List<String> sent(List<LiveEffect> fx) => [
      for (final e in fx)
        if (e is SendEffect && e.frame['op'] == 'typing') '${e.frame['state']}',
    ];
    var s = connect(LiveState(client));
    var r = run(s, const TypingInput('g12', on: true));
    expect(sent(r.effects), ['on']);
    r = run(r.state, const TypingInput('g12', on: false), 500);
    expect(sent(r.effects), ['off']);
    expect(r.state.typingAt['g12'], 0, reason: 'last `on` kept');
    r = run(r.state, const TypingInput('g12', on: true), 1000);
    expect(sent(r.effects), isEmpty);
    r = run(r.state, const TypingInput('g12', on: true), 2000);
    expect(sent(r.effects), ['on']);
    s = r.state;
    for (var i = 0; i < 50; i++) {
      s = run(s, TypingInput('g${100 + i}', on: true), 10000 + i * 1000).state;
    }
    expect(s.typingAt.length, lessThanOrEqualTo(2));
    final closed = run(s, SocketCloseInput(s.sockGen, 1006), 70100).state;
    expect(closed.typingAt, isEmpty);
    s = connect(closed, 70200);
    r = run(s, const TypingInput('g12', on: true), 70500);
    expect(sent(r.effects), ['on']);
    expect(run(r.state, const WakeInput(), 70600).state.typingAt, isEmpty);
    expect(run(r.state, const StopInput(), 70600).state.typingAt, isEmpty);
    // Not sent at all without a live socket.
    expect(
      run(LiveState(client), const TypingInput('g1', on: true)).effects,
      isEmpty,
    );
  });

  // Review a1a #3: a pause (stop) and resume (start) must not turn a
  // rate-limit hold, a 4429 hold, the backoff step or live-off's recheck
  // into a ticket at every foreground.
  group('L78(2) rewind to the stored cursor after a store reset', () {
    test('a ready socket drops and the new auth carries the stored cursor; '
        'the id window is cleared', () {
      final ready = connect(LiveState(client));
      expect(ready.cursor, '100');
      final r1 = run(
        ready,
        const RewindInput(StoredCursor(subject: 'm1', cursor: '90')),
        1000,
      );
      expect(r1.state.cursor, '90');
      expect(r1.state.seen, isEmpty);
      expect(effectOf<CloseSocketEffect>(r1.effects)?.reason, 'rewind');
      final t = effectOf<FetchTicketEffect>(r1.effects)!;
      final r2 = run(r1.state, TicketResultInput(t.gen, on()), 1000);
      expect(notesOf(r2.effects), isNot(contains(const ReloadNote('fresh'))));
      final o = effectOf<OpenSocketEffect>(r2.effects)!;
      final r3 = run(r2.state, SocketOpenInput(o.gen), 1000);
      expect(effectOf<SendEffect>(r3.effects)!.frame['cursor'], '90');
    });

    test('nothing stored (a new store): the next ticket starts from head and '
        'says fresh', () {
      final ready = connect(LiveState(client));
      final r1 = run(ready, const RewindInput(null), 1000);
      expect(r1.state.cursor, isNull);
      final t = effectOf<FetchTicketEffect>(r1.effects)!;
      final r2 = run(r1.state, TicketResultInput(t.gen, on()), 1000);
      expect(notesOf(r2.effects), contains(const ReloadNote('fresh')));
      expect(r2.state.cursor, '100');
    });

    test('idle: no effects; the next start uses the rewound cursor', () {
      final r1 = run(
        LiveState(client),
        const RewindInput(StoredCursor(subject: 'm1', cursor: '70')),
      );
      expect(r1.effects, isEmpty);
      expect(r1.state.phase, LivePhase.idle);
      final r2 = run(r1.state, const StartInput());
      final t = effectOf<FetchTicketEffect>(r2.effects)!;
      final r3 = run(r2.state, TicketResultInput(t.gen, on()));
      final o = effectOf<OpenSocketEffect>(r3.effects)!;
      final r4 = run(r3.state, SocketOpenInput(o.gen));
      expect(effectOf<SendEffect>(r4.effects)!.frame['cursor'], '70');
    });

    test('a long-poll in flight is aborted and a new ticket asked for', () {
      final r0 = afterTicket(on({'transport': 'poll'}));
      expect(r0.state.phase, LivePhase.polling);
      expect(effectOf<PollEffect>(r0.effects), isNotNull);
      final r1 = run(
        r0.state,
        const RewindInput(StoredCursor(subject: 'm1', cursor: '60')),
      );
      expect(effectOf<AbortPollEffect>(r1.effects), isNotNull);
      expect(effectOf<FetchTicketEffect>(r1.effects), isNotNull);
      expect(r1.state.cursor, '60');
    });
  });

  group('pause and resume keep the waits', () {
    test('ticket 429 retry_after 30 → stop → start at +5 s waits the rest', () {
      final limited = afterTicket(
        const HttpFail(429, {'retry_after': 30}),
        now: 1000,
      );
      final stopped = run(limited.state, const StopInput(), 2000);
      expect(stopped.state.phase, LivePhase.idle);
      final started = run(stopped.state, const StartInput(), 6000);
      expect(effectOf<FetchTicketEffect>(started.effects), isNull);
      expect(started.state.phase, LivePhase.waiting);
      expect(timerOf(started.effects, LiveTimer.retry), 25000);
      // Foreground (visible) inside the hold still waits.
      expect(
        effectOf<FetchTicketEffect>(
          run(started.state, const VisibleInput(), 7000).effects,
        ),
        isNull,
      );
      final due = run(started.state, const TimerInput(LiveTimer.retry), 31000);
      expect(effectOf<FetchTicketEffect>(due.effects), isNotNull);
      // After the hold, a start asks at once.
      final late = run(
        run(limited.state, const StopInput(), 2000).state,
        const StartInput(),
        40000,
      );
      expect(effectOf<FetchTicketEffect>(late.effects), isNotNull);
    });

    test('close 4429 → stop → start keeps the 30 s hold', () {
      final s = connect(LiveState(client));
      final tooMany = run(s, SocketCloseInput(s.sockGen, 4429));
      final again = run(
        run(tooMany.state, const StopInput(), 1000).state,
        const StartInput(),
        10000,
      );
      expect(effectOf<FetchTicketEffect>(again.effects), isNull);
      expect(again.state.phase, LivePhase.waiting);
      expect(timerOf(again.effects, LiveTimer.retry), greaterThan(15000));
    });

    test('backoff step goes on across a pause', () {
      final s = connect(LiveState(client));
      var r = run(s, SocketCloseInput(s.sockGen, 1006));
      expect(r.state.attempt, 1);
      final waitMs = timerOf(r.effects, LiveTimer.retry)!;
      r = run(
        run(r.state, const StopInput(), 100).state,
        const StartInput(),
        200,
      );
      expect(r.state.phase, LivePhase.waiting);
      expect(timerOf(r.effects, LiveTimer.retry), waitMs - 200);
      expect(r.state.attempt, 1);
      // Foreground cuts an ordinary backoff short (core §3.10), but the
      // ladder keeps its place.
      r = run(r.state, const VisibleInput(), 300);
      final t = effectOf<FetchTicketEffect>(r.effects)!;
      r = run(r.state, TicketResultInput(t.gen, const HttpFail(0)), 300);
      expect(r.state.attempt, 2);
    });

    test('live off (4403 / enabled false) → stop → start keeps the 15 min '
        'recheck', () {
      final off = afterTicket(
        const HttpOk({'enabled': false, 'reason': 'company_off'}),
      );
      expect(off.state.phase, LivePhase.off);
      final again = run(
        run(off.state, const StopInput(), 60000).state,
        const StartInput(),
        120000,
      );
      expect(effectOf<FetchTicketEffect>(again.effects), isNull);
      expect(again.state.phase, LivePhase.off);
      expect(again.state.reason, 'company_off');
      expect(timerOf(again.effects, LiveTimer.recheck), recheckMs - 120000);
      final s = connect(LiveState(client));
      final closed = run(s, SocketCloseInput(s.sockGen, 4403));
      final back = run(
        run(closed.state, const StopInput(), 10).state,
        const StartInput(),
        20,
      );
      expect(back.state.phase, LivePhase.off);
      expect(effectOf<FetchTicketEffect>(back.effects), isNull);
    });

    test('stop(forget) (sign-out) and terminal phases start fresh', () {
      final limited = afterTicket(
        const HttpFail(429, {'retry_after': 30}),
        now: 1000,
      );
      final forgot = run(
        run(limited.state, const StopInput(forget: true), 2000).state,
        const StartInput(),
        3000,
      );
      expect(effectOf<FetchTicketEffect>(forgot.effects), isNotNull);
      expect(forgot.state.attempt, 0);
      final off = afterTicket(
        const HttpOk({'enabled': false, 'reason': 'company_off'}),
      );
      final fresh = run(
        run(off.state, const StopInput(forget: true), 10).state,
        const StartInput(),
        20,
      );
      expect(effectOf<FetchTicketEffect>(fresh.effects), isNotNull);
      final signedOut = afterTicket(
        const HttpFail(401, {'code': 'session_revoked'}),
      );
      expect(signedOut.state.phase, LivePhase.signedOut);
      final restart = run(signedOut.state, const StartInput(), 30);
      expect(effectOf<FetchTicketEffect>(restart.effects), isNotNull);
    });
  });

  test('stop forgets a server-directed long-poll and its timer', () {
    final r = afterTicket(on({'transport': 'poll'}));
    final stopped = run(r.state, const StopInput());
    expect(stopped.state.pollByServer, isFalse);
    expect(stopped.state.phase, LivePhase.idle);
    expect(
      stopped.effects.whereType<ClearTimerEffect>().map((e) => e.name),
      containsAll(LiveTimer.values),
    );
  });

  group('order', () {
    LiveEvent ev(String id, String at, [String type = 'chat.message.edited']) =>
        LiveEvent(id: id, type: type, at: at, data: const {});

    test('times compare to the microsecond, zones included', () {
      expect(
        cmpTime('2026-12-10T09:30:01.123456Z', '2026-12-10T09:30:01.123457Z'),
        -1,
      );
      expect(
        cmpTime('2026-12-10T09:30:01.1234Z', '2026-12-10T09:30:01.123400Z'),
        0,
      );
      expect(
        cmpTime('2026-12-10T15:00:01.000001+05:30', '2026-12-10T09:30:01Z'),
        1,
      );
      expect(cmpTime('2026-12-10T15:00:01+0530', '2026-12-10T09:30:01Z'), 0);
      expect(cmpTime(null, '2026-12-10T09:30:01Z'), -1);
    });

    test('tasks by rev (tombstones too); task.placed by updated_at', () {
      expect(taskRevWins(null, 1), isTrue);
      expect(taskRevWins(5, 4), isFalse);
      expect(taskRevWins(5, 5), isFalse);
      expect(taskRevWins(5, 6), isTrue);
      expect(taskRevWins(8, 7), isFalse);
      expect(
        placementWins('2026-12-10T09:30:02Z', '2026-12-10T09:30:01Z'),
        isFalse,
      );
      expect(
        placementWins('2026-12-10T09:30:02Z', '2026-12-10T09:30:02Z'),
        isFalse,
      );
      expect(
        placementWins('2026-12-10T09:30:02Z', '2026-12-10T09:30:03Z'),
        isTrue,
      );
      expect(placementWins(null, '2026-12-10T09:30:03Z'), isTrue);
    });

    test('chat snapshots by envelope `at` (ties → higher id); a lower id is '
        'not dropped for being lower', () {
      final held = stampOf(ev('500', '2026-12-10T09:30:01.000002Z'));
      expect(
        snapshotWins(held, ev('499', '2026-12-10T09:30:01.000003Z')),
        isTrue,
      );
      expect(
        snapshotWins(held, ev('501', '2026-12-10T09:30:01.000001Z')),
        isFalse,
      );
      expect(
        snapshotWins(held, ev('501', '2026-12-10T09:30:01.000002Z')),
        isTrue,
      );
      expect(
        snapshotWins(held, ev('499', '2026-12-10T09:30:01.000002Z')),
        isFalse,
      );
      expect(snapshotWins(null, ev('1', '2026-12-10T09:30:01Z')), isTrue);
      final conv = stampOf(
        ev('900', '2026-12-10T10:00:00Z', 'chat.conversation.upsert'),
      );
      expect(
        snapshotWins(
          conv,
          ev('880', '2026-12-10T09:59:00Z', 'chat.conversation.removed'),
        ),
        isFalse,
      );
    });

    test('a REST line with edited_at is not overwritten by an older replayed '
        'edit (L10)', () {
      final rest = restLineStamp(
        at: '2026-12-10T09:00:00Z',
        editedAt: '2026-12-10T09:05:00.000010Z',
      );
      expect(rest, const Stamp(at: '2026-12-10T09:05:00.000010Z'));
      expect(snapshotWins(rest, ev('700', '2026-12-10T09:04:00Z')), isFalse);
      expect(
        snapshotWins(rest, ev('701', '2026-12-10T09:05:00.000010Z')),
        isTrue,
      );
      expect(
        restLineStamp(createdAt: '2026-12-10T08:00:00Z').at,
        '2026-12-10T08:00:00Z',
      );
    });

    test('read marks only move forward; admin chat delivery only upgrades; '
        'one line once per view (L7)', () {
      expect(
        readMarkWins('2026-12-10T09:30:00Z', '2026-12-10T09:29:00Z'),
        isFalse,
      );
      expect(
        readMarkWins('2026-12-10T09:30:00Z', '2026-12-10T09:31:00Z'),
        isTrue,
      );
      expect(readMarkWins(null, '2026-12-10T09:31:00Z'), isTrue);
      expect(
        upgradeDelivery(DeliveryState.read, DeliveryState.delivered),
        DeliveryState.read,
      );
      expect(
        upgradeDelivery(null, DeliveryState.delivered),
        DeliveryState.delivered,
      );
      Object idOf(Map<String, Object?> m) => m['id']!;
      var thread = <Map<String, Object?>>[];
      thread = upsertById(thread, {'id': 501, 'body': 'on it'}, idOf: idOf);
      thread = upsertById(thread, {'id': '501', 'body': 'on it'}, idOf: idOf);
      expect(thread, hasLength(1));
      final same = upsertById(
        thread,
        {'id': 501},
        idOf: idOf,
        wins: (_, _) => false,
      );
      expect(identical(same, thread), isTrue);
    });

    test('undo countdown from `until` and the server clock', () {
      const clock = ServerClock(server: 1000000, local: 500);
      final until = isoAt(1000000 + 200000);
      expect(undoSecondsLeft(until, clock, 500), 200);
      expect(undoSecondsLeft(until, clock, 50500), 150);
      expect(undoSecondsLeft(until, clock, 900000), 0);
      expect(undoSecondsLeft(null, clock, 0), 0);
    });

    test('reload targets for every type that can be cut, none for whole '
        'events', () {
      LiveEvent cut(String type, Object data) => LiveEvent(
        id: '1',
        type: type,
        at: '2026-12-10T09:30:00Z',
        data: data,
        fetch: true,
      );
      expect(
        reloadTarget(
          cut('chat.message.new', {'conversation_id': 12, 'line_id': 900}),
        ),
        const ReloadTarget(ReloadKind.chatNew, id: 12, lineId: 900),
      );
      expect(
        reloadTarget(
          cut('chat.message.edited', {'conversation_id': 3, 'line_id': 4}),
        ),
        const ReloadTarget(ReloadKind.chatEdited, id: 3, lineId: 4),
      );
      expect(
        reloadTarget(cut('chat.conversation.upsert', {'conversation_id': 3})),
        const ReloadTarget(ReloadKind.conversation, id: 3),
      );
      expect(
        reloadTarget(
          cut('admin_chat.message.updated', {
            'member_id': 34,
            'message_id': 501,
          }),
        ),
        const ReloadTarget(ReloadKind.adminChat, id: 34, lineId: 501),
      );
      expect(
        reloadTarget(
          cut('task.chat.message.new', {'task_id': 9, 'line_id': 77}),
        ),
        const ReloadTarget(ReloadKind.taskChat, id: 9, lineId: 77),
      );
      expect(
        reloadTarget(cut('task.upsert', {'task_id': 4, 'rev': 7})),
        const ReloadTarget(ReloadKind.task, id: 4, rev: 7),
      );
      expect(reloadTarget(cut('chat.read', {'conversation_id': 3})), isNull);
      expect(
        reloadTarget(
          const LiveEvent(
            id: '1',
            type: 'task.upsert',
            at: 'x',
            data: {'task_id': 1},
          ),
        ),
        isNull,
      );
    });
  });
}
