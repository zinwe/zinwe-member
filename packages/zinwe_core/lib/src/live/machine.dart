/// Live channel state machine (core §2 fallback ladder, §3.3–§3.13, §7.3).
/// A port of the web client's `machine.ts` (portal F1), kept rule for rule.
///
/// Pure: `step(state, input, ctx)` returns the next state and a list of
/// effects; the driver (`LiveClient`) runs the effects (HTTP, socket, timers,
/// storage) and feeds their results back as inputs. Time and randomness come
/// in through [StepContext], so tests are exact.
///
/// Phases:
///   idle → ticketing → connecting → replaying → synced   (socket path)
///                    ↘ polling                            (long-poll, §3.11)
///   waiting  = backoff before the next ticket
///   off      = live off (ticket `enabled: false`, 4403): REST polling,
///              recheck `GET /api/live/config/`
///   replaced = 4409: REST polling, one new ticket when the app comes to the
///              foreground
///   updateRequired (4426 / 426), consentRequired (403 `consent_required`),
///   signedOut (401, or 403 with a session code): stop, tell the app.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'ids.dart';
import 'types.dart';

// ---- constants (core §2, §3.10, §3.12, §3.13, §7.3) ----

/// Backoff after a drop: 1, 2, 4, 8, 16, 30 s cap (§3.10).
const List<int> backoffStepsMs = [1000, 2000, 4000, 8000, 16000, 30000];

/// ±30 % jitter on every backoff (§3.10).
const double jitter = 0.3;

/// Backoff resets after 60 s connected (§3.10).
const int stableMs = 60000;

/// Server heartbeat when the ticket names none (§3.10).
const int defaultHeartbeatS = 25;

/// No frame for heartbeat + 20 s → send `ping` (§3.10).
const int idleExtraMs = 20000;

/// No `pong` within 10 s → reconnect (§3.10).
const int pongMs = 10000;

/// No `ready` within 15 s of opening → a failed open (server closes 4408 at
/// 10 s).
const int handshakeMs = 15000;

/// 4403 / config recheck (§3.10, §3.1).
const int recheckMs = 15 * 60000;

/// 3 failed socket opens within 2 minutes → long-poll (§2).
const int wsFailWindowMs = 2 * 60000;
const int wsFailsToPoll = 3;

/// While on long-poll, try the socket again every 10 minutes (§2).
const int wsRetryMs = 10 * 60000;

/// Ticket call failed 3 times in a row → REST polling at today's intervals.
const int ticketFailsToRest = 3;

/// Socket down > 20 s → polls back to today's intervals (§7.3).
const int graceMs = 20000;

/// While live is healthy the remaining REST polls stretch to 5 min (§7.3).
const int stretchedPollMs = 5 * 60000;

/// Long-poll: at least 1 s between polls (§3.11, §3.12).
const int pollGapMs = 1000;

/// 1012 / 1001: reconnect at once with 0–5 s jitter (§3.10).
const int restartJitterMs = 5000;

/// 4429: backoff starts at 30 s (§3.13).
const int tooManyStartMs = 30000;

/// One `typing on` per room per 2 s per socket (§3.12).
const int typingOnGapMs = 2000;

// ---- state ----

enum LivePhase {
  idle,
  ticketing,
  connecting,
  replaying,
  synced,
  polling,
  waiting,
  off,
  replaced,
  updateRequired,
  consentRequired,
  signedOut;

  /// Ends the run until the app acts (sign in again, update, accept).
  bool get isTerminal =>
      this == updateRequired || this == consentRequired || this == signedOut;

  bool get isSocket =>
      this == connecting || this == replaying || this == synced;
}

enum LiveMode { ws, poll }

/// Where updates come from now: the socket, the long-poll, or REST polling.
enum LiveTransport { ws, poll, rest }

enum LiveTimer {
  retry,
  stable,
  handshake,
  idle,
  pong,
  recheck,
  wsRetry,
  grace,
  pollNext,
}

/// Server clock anchor (§3.8 "Time inside events"): [server] ms at local
/// [local] ms.
@immutable
final class ServerClock {
  const ServerClock({required this.server, required this.local});

  final int server;
  final int local;
}

/// The machine's whole state. [step] never changes the state it is given:
/// it works on a [copy].
final class LiveState {
  LiveState(this.client);

  LivePhase phase = LivePhase.idle;

  /// Transport for the next connection: moves to poll after 3 failed opens.
  LiveMode mode = LiveMode.ws;

  /// This socket open is the 10-minute retry from long-poll.
  bool wsProbe = false;
  final LiveClientInfo client;
  String? subject;
  String? cursor;

  /// Last 500 event ids (dedupe, §3.8).
  List<String> seen = const [];

  /// Backoff step for the next drop.
  int attempt = 0;
  int ticketFailures = 0;

  /// Local times of failed socket opens in the last 2 minutes.
  List<int> wsFailures = const [];

  /// Request / socket generations: results with an old one are ignored.
  int gen = 0;
  int ticketGen = 0;
  int configGen = 0;
  int sockGen = 0;
  int pollGen = 0;
  String? wsTicket;
  String? pollTicket;
  String? pollUrl;

  /// Long-poll got its first answer (counts as "connected" for §7.3).
  bool pollHealthy = false;
  int lastPollAt = 0;
  int heartbeatMs = defaultHeartbeatS * 1000;
  int pingN = 0;
  bool awaitingPong = false;
  ServerClock? clock;

  /// Local time of the last frame on the current socket.
  int lastFrameAt = 0;

  /// The server's `closing` frame, kept for the close that follows it.
  ({int code, String reason})? closing;

  /// Why live is not running, for the status line.
  String? reason;

  /// §7.3: true while the remaining REST polls may stretch to 5 min.
  bool stretch = false;

  /// Local time live stopped being healthy while polls were stretched.
  int? downSince;
  Map<String, int> typingAt = const {};

  /// Local time before which `visible` / `wake` may not take a ticket early.
  int holdUntil = 0;

  /// Local time the waiting phase takes its next ticket (0 = none). Kept
  /// across a pause (`StopInput` without `forget`), so a resume continues
  /// the wait instead of asking at once.
  int retryAt = 0;

  /// Local time of the next config recheck while live is off (0 = none).
  /// Kept across a pause like [retryAt].
  int offUntil = 0;

  /// Polling because the ticket said `transport: poll`.
  bool pollByServer = false;

  LiveState copy() => LiveState(client)
    ..phase = phase
    ..mode = mode
    ..wsProbe = wsProbe
    ..subject = subject
    ..cursor = cursor
    ..seen = seen
    ..attempt = attempt
    ..ticketFailures = ticketFailures
    ..wsFailures = wsFailures
    ..gen = gen
    ..ticketGen = ticketGen
    ..configGen = configGen
    ..sockGen = sockGen
    ..pollGen = pollGen
    ..wsTicket = wsTicket
    ..pollTicket = pollTicket
    ..pollUrl = pollUrl
    ..pollHealthy = pollHealthy
    ..lastPollAt = lastPollAt
    ..heartbeatMs = heartbeatMs
    ..pingN = pingN
    ..awaitingPong = awaitingPong
    ..clock = clock
    ..lastFrameAt = lastFrameAt
    ..closing = closing
    ..reason = reason
    ..stretch = stretch
    ..downSince = downSince
    ..typingAt = typingAt
    ..holdUntil = holdUntil
    ..retryAt = retryAt
    ..offUntil = offUntil
    ..pollByServer = pollByServer;
}

// ---- inputs ----

@immutable
sealed class LiveInput {
  const LiveInput();
}

/// Begin. [stored] = the cursor kept from the last run, if any.
/// Starts the channel. After a pause (`StopInput` without `forget`) a
/// rate-limit hold, a backoff wait or live-off's recheck still pending
/// carries on instead of taking a ticket at once (core §3.10, §3.12).
final class StartInput extends LiveInput {
  const StartInput([this.stored]);
  final StoredCursor? stored;
}

/// Stops the channel. [forget] also drops the waits a later start would
/// honour (rate-limit hold, backoff step, live-off recheck): for sign-out,
/// where the next start is someone's fresh session.
final class StopInput extends LiveInput {
  const StopInput({this.forget = false});

  final bool forget;
}

final class TicketResultInput extends LiveInput {
  const TicketResultInput(this.gen, this.result);
  final int gen;
  final HttpResult result;
}

final class ConfigResultInput extends LiveInput {
  const ConfigResultInput(this.gen, this.result);
  final int gen;
  final HttpResult result;
}

final class SocketOpenInput extends LiveInput {
  const SocketOpenInput(this.gen);
  final int gen;
}

final class SocketMessageInput extends LiveInput {
  const SocketMessageInput(this.gen, this.data);
  final int gen;
  final String data;
}

final class SocketCloseInput extends LiveInput {
  const SocketCloseInput(this.gen, this.code);
  final int gen;
  final int code;
}

final class PollResultInput extends LiveInput {
  const PollResultInput(this.gen, this.result);
  final int gen;
  final HttpResult result;
}

final class TimerInput extends LiveInput {
  const TimerInput(this.name);
  final LiveTimer name;
}

/// The app came to the foreground.
final class VisibleInput extends LiveInput {
  const VisibleInput();
}

/// Network came back, or the phone woke: reconnect at once (§3.10).
final class WakeInput extends LiveInput {
  const WakeInput();
}

/// Go back to the cursor the store holds (L78(2)): the store was reset, or
/// a batch of events could not be written and rolled back with its cursor.
/// [stored] null = the store holds none: the next ticket starts from the
/// server's `head` and asks for a full reload (`fresh`). The ids seen so far
/// are forgotten, so replayed events reach the store again (it dedupes by id
/// itself). A socket or a long-poll in flight reconnects at once, so the
/// replay starts from that cursor and nothing in between is skipped.
final class RewindInput extends LiveInput {
  const RewindInput(this.stored);
  final StoredCursor? stored;
}

final class TypingInput extends LiveInput {
  const TypingInput(this.room, {required this.on});
  final String room;
  final bool on;
}

/// The member accepted the notice (`POST /api/member/consent/`, §4.5).
final class ConsentAcceptedInput extends LiveInput {
  const ConsentAcceptedInput();
}

/// The driver caught a throw: recover so the machine never sits with no
/// timer.
final class FaultInput extends LiveInput {
  const FaultInput();
}

// ---- notes (what the app hears) ----

@immutable
sealed class LiveNote {
  const LiveNote();
}

final class EventNote extends LiveNote {
  const EventNote(this.event, {required this.replay});
  final LiveEvent event;
  final bool replay;
}

/// Replay finished (or the first long-poll answer came back): reload unread
/// counts over REST (§3.8).
final class SyncedNote extends LiveNote {
  const SyncedNote(this.replayed, this.transport);
  final int replayed;
  final LiveMode transport;

  @override
  bool operator ==(Object other) =>
      other is SyncedNote &&
      other.replayed == replayed &&
      other.transport == transport;

  @override
  int get hashCode => Object.hash(replayed, transport);

  @override
  String toString() => 'SyncedNote($replayed, $transport)';
}

/// Drop chat / task caches and reload over REST. `fresh` = first connect.
final class ReloadNote extends LiveNote {
  const ReloadNote(this.reason);
  final String reason;

  @override
  bool operator ==(Object other) =>
      other is ReloadNote && other.reason == reason;

  @override
  int get hashCode => reason.hashCode;

  @override
  String toString() => 'ReloadNote($reason)';
}

final class TypingNote extends LiveNote {
  const TypingNote({
    required this.room,
    required this.by,
    required this.on,
    required this.expiresIn,
  });
  final String room;
  final TypingBy by;
  final bool on;
  final int expiresIn;

  @override
  bool operator ==(Object other) =>
      other is TypingNote &&
      other.room == room &&
      other.by == by &&
      other.on == on &&
      other.expiresIn == expiresIn;

  @override
  int get hashCode => Object.hash(room, by, on, expiresIn);
}

final class ServerErrorNote extends LiveNote {
  const ServerErrorNote(this.code, this.detail);
  final String code;
  final String detail;

  @override
  bool operator ==(Object other) =>
      other is ServerErrorNote && other.code == code && other.detail == detail;

  @override
  int get hashCode => Object.hash(code, detail);
}

/// The ticket call, or the config recheck, answered 401 (or 403 with a
/// session code): sign out and show [code] (§3.13 4401).
final class SignedOutNote extends LiveNote {
  const SignedOutNote(this.code);
  final String? code;

  @override
  bool operator ==(Object other) =>
      other is SignedOutNote && other.code == code;

  @override
  int get hashCode => code.hashCode;

  @override
  String toString() => 'SignedOutNote($code)';
}

/// 426 / 4426: show "Update Zinwe" (§6). [info] = the 426 body if any.
final class UpdateRequiredNote extends LiveNote {
  const UpdateRequiredNote(this.info);
  final Object? info;
}

/// Ticket 403 `consent_required` (§4.5): show the notice, no retry loop.
final class ConsentRequiredNote extends LiveNote {
  const ConsentRequiredNote();

  @override
  bool operator ==(Object other) => other is ConsentRequiredNote;

  @override
  int get hashCode => (ConsentRequiredNote).hashCode;
}

// ---- effects ----

@immutable
sealed class LiveEffect {
  const LiveEffect();
}

final class FetchTicketEffect extends LiveEffect {
  const FetchTicketEffect(this.gen);
  final int gen;
}

final class FetchConfigEffect extends LiveEffect {
  const FetchConfigEffect(this.gen);
  final int gen;
}

final class OpenSocketEffect extends LiveEffect {
  const OpenSocketEffect(this.gen, this.url);
  final int gen;
  final String url;
}

final class SendEffect extends LiveEffect {
  const SendEffect(this.frame);
  final Map<String, Object?> frame;
}

final class CloseSocketEffect extends LiveEffect {
  const CloseSocketEffect(this.code, this.reason);
  final int code;
  final String reason;
}

final class PollEffect extends LiveEffect {
  const PollEffect(this.gen, this.url, this.ticket, this.after);
  final int gen;
  final String url;
  final String ticket;
  final String? after;
}

final class AbortPollEffect extends LiveEffect {
  const AbortPollEffect();
}

final class SetTimerEffect extends LiveEffect {
  const SetTimerEffect(this.name, this.ms);
  final LiveTimer name;
  final int ms;
}

final class ClearTimerEffect extends LiveEffect {
  const ClearTimerEffect(this.name);
  final LiveTimer name;
}

final class StoreCursorEffect extends LiveEffect {
  const StoreCursorEffect(this.value);
  final StoredCursor value;
}

final class NotifyEffect extends LiveEffect {
  const NotifyEffect(this.note);
  final LiveNote note;
}

@immutable
final class StepContext {
  const StepContext({required this.now, required this.rand});

  /// Local clock, ms.
  final int now;

  /// One random number in [0, 1) for this step's jitter.
  final double rand;
}

typedef StepResult = ({LiveState state, List<LiveEffect> effects});

/// Backoff delay for drop number [attempt] (0-based) with jitter.
int backoffMs(int attempt, double rand) {
  final base =
      backoffStepsMs[math.min(math.max(attempt, 0), backoffStepsMs.length - 1)];
  return (base * (1 - jitter + rand * 2 * jitter)).round();
}

// ---- status ----

@immutable
final class LiveStatus {
  const LiveStatus({
    required this.phase,
    required this.transport,
    required this.stretchPolls,
    this.subject,
    this.cursor,
    this.reason,
  });

  final LivePhase phase;
  final LiveTransport transport;

  /// §7.3: stretch chat / task / feed polls to [stretchedPollMs] while true.
  final bool stretchPolls;
  final String? subject;
  final String? cursor;
  final String? reason;

  @override
  bool operator ==(Object other) =>
      other is LiveStatus &&
      other.phase == phase &&
      other.transport == transport &&
      other.stretchPolls == stretchPolls &&
      other.subject == subject &&
      other.cursor == cursor &&
      other.reason == reason;

  @override
  int get hashCode =>
      Object.hash(phase, transport, stretchPolls, subject, cursor, reason);

  @override
  String toString() => 'LiveStatus($phase, $transport, $reason)';
}

LiveStatus statusOf(LiveState s) => LiveStatus(
  phase: s.phase,
  transport: s.phase == LivePhase.synced || s.phase == LivePhase.replaying
      ? LiveTransport.ws
      : s.phase == LivePhase.polling && s.pollHealthy
      ? LiveTransport.poll
      : LiveTransport.rest,
  stretchPolls: s.stretch,
  subject: s.subject,
  cursor: s.cursor,
  reason: s.reason,
);

/// The interval a REST poll should use now: today's, or the 5 min safety
/// poll while live is healthy (§7.3).
int pollIntervalMs(int todayMs, {required bool stretchPolls}) =>
    stretchPolls ? math.max(todayMs, stretchedPollMs) : todayMs;

/// Server time now, from the latest `ready` / `hb` / poll `server_time`.
int serverNowOf(ServerClock? clock, int localNow) =>
    clock == null ? localNow : clock.server + (localNow - clock.local);

// ---- draft helpers ----

final class _Draft {
  _Draft(this.s, this.ctx);
  final LiveState s;
  final StepContext ctx;
  final List<LiveEffect> fx = [];

  void timer(LiveTimer name, num ms) =>
      fx.add(SetTimerEffect(name, math.max(0, ms.round())));

  void clear(Iterable<LiveTimer> names) {
    for (final n in names) {
      fx.add(ClearTimerEffect(n));
    }
  }

  void note(LiveNote n) => fx.add(NotifyEffect(n));

  int nextGen() => ++s.gen;
}

void _storeCursor(_Draft d, Object? raw, {bool force = false}) {
  final cursor = toCursor(raw);
  final subject = d.s.subject;
  if (cursor == null || subject == null) return;
  final next = force ? cursor : maxCursor(d.s.cursor, cursor);
  if (next == null) return;
  if (!force && next == d.s.cursor) return;
  d.s.cursor = next;
  d.fx.add(StoreCursorEffect(StoredCursor(subject: subject, cursor: next)));
}

void _setClock(_Draft d, Object? serverTime) {
  if (serverTime is! String || serverTime.isEmpty) return;
  final t = DateTime.tryParse(serverTime);
  if (t != null) {
    d.s.clock = ServerClock(server: t.millisecondsSinceEpoch, local: d.ctx.now);
  }
}

void _healthy(_Draft d) {
  d.clear([LiveTimer.grace]);
  d.s.stretch = true;
  d.s.downSince = null;
}

void _unhealthy(_Draft d) {
  // Armed once per outage: failed reconnects inside the grace don't push it.
  if (d.s.stretch && d.s.downSince == null) {
    d.s.downSince = d.ctx.now;
    d.timer(LiveTimer.grace, graceMs);
  }
}

void _rest(_Draft d) {
  d.clear([LiveTimer.grace]);
  d.s.stretch = false;
  d.s.downSince = null;
}

void _dropSocket(_Draft d, int code, String reason) {
  if (d.s.sockGen != 0) d.fx.add(CloseSocketEffect(code, reason));
  d.s
    ..sockGen = 0
    ..wsTicket = null
    ..awaitingPong = false
    ..closing = null
    // The 1-`on`-per-2-s limit is per socket (§3.12).
    ..typingAt = const {};
  d.clear([
    LiveTimer.handshake,
    LiveTimer.idle,
    LiveTimer.pong,
    LiveTimer.stable,
  ]);
}

void _dropPoll(_Draft d) {
  if (d.s.pollGen != 0) d.fx.add(const AbortPollEffect());
  d.s
    ..pollGen = 0
    ..pollHealthy = false;
  d.clear([LiveTimer.pollNext]);
}

void _beginTicket(_Draft d) {
  d.clear([LiveTimer.retry, LiveTimer.recheck]);
  d.s
    ..retryAt = 0
    ..offUntil = 0
    ..phase = LivePhase.ticketing
    ..ticketGen = d.nextGen();
  d.fx.add(FetchTicketEffect(d.s.ticketGen));
}

void _waitThenTicket(_Draft d, num ms) {
  if (ms <= 0) {
    _beginTicket(d);
    return;
  }
  d.s
    ..phase = LivePhase.waiting
    ..retryAt = d.ctx.now + ms.round();
  d.timer(LiveTimer.retry, ms);
}

int _backoff(_Draft d) {
  final ms = backoffMs(d.s.attempt, d.ctx.rand);
  d.s.attempt += 1;
  return ms;
}

void _resetLadder(_Draft d) {
  d.s
    ..mode = LiveMode.ws
    ..wsProbe = false
    ..wsFailures = const []
    ..pollByServer = false;
  d.clear([LiveTimer.wsRetry]);
}

void _goOff(_Draft d, String reason, num recheck) {
  _dropSocket(d, 1000, 'off');
  _dropPoll(d);
  _rest(d);
  _resetLadder(d);
  d.s
    ..phase = LivePhase.off
    ..reason = reason
    ..retryAt = 0;
  d.clear([LiveTimer.retry]);
  _recheckIn(d, recheck);
}

/// Arms live-off's config recheck and remembers when it is due.
void _recheckIn(_Draft d, num ms) {
  d.s.offUntil = d.ctx.now + ms.round();
  d.timer(LiveTimer.recheck, ms);
}

void _terminal(_Draft d, LivePhase phase, String? reason, LiveNote n) {
  _dropSocket(d, 1000, phase.name);
  _dropPoll(d);
  _rest(d);
  _resetLadder(d);
  d.clear(LiveTimer.values);
  d.s
    ..phase = phase
    ..reason = reason
    ..retryAt = 0
    ..offUntil = 0;
  d.note(n);
}

Object? _field(Object? body, String key) => body is Map ? body[key] : null;

String? _code(Object? body) {
  final v = _field(body, 'code');
  return v is String ? v : null;
}

const Set<String> _authCodes = {
  'app_access_off',
  'member_inactive',
  'not_authenticated',
  'authentication_failed',
};

/// A 403 code that means the session itself is gone (§4.2 / §3.13 slugs),
/// not that live is off. Only these sign out on a 403.
bool isAuthCode(String? code) =>
    code != null && (code.startsWith('session_') || _authCodes.contains(code));

/// One rule for a refused ticket call and a refused config recheck:
/// 401 or 403 + session code → signed out; 403 `consent_required` → notice;
/// 426 → update; any other 403 → off. `false` = not a refusal.
bool _refused(_Draft d, int status, Object? body) {
  final code = _code(body);
  if (status == 401 || (status == 403 && isAuthCode(code))) {
    _terminal(
      d,
      LivePhase.signedOut,
      code ?? 'signed_out',
      SignedOutNote(code),
    );
    return true;
  }
  if (status == 403 && code == 'consent_required') {
    _terminal(d, LivePhase.consentRequired, code, const ConsentRequiredNote());
    return true;
  }
  if (status == 403) {
    _goOff(d, code ?? 'live_off', recheckMs);
    return true;
  }
  if (status == 426) {
    _terminal(
      d,
      LivePhase.updateRequired,
      'update_required',
      UpdateRequiredNote(body),
    );
    return true;
  }
  return false;
}

num? _positive(Object? v) {
  final n = v is num ? v : (v is String ? num.tryParse(v) : null);
  return n != null && n.isFinite && n > 0 ? n : null;
}

int? _retryAfterMs(Object? body) {
  final v = _positive(_field(body, 'retry_after'));
  return v == null ? null : (v * 1000).round();
}

String? _nonEmpty(Object? v) => v is String && v.trim().isNotEmpty ? v : null;

/// A read ticket answer.
@immutable
final class TicketAnswer {
  const TicketAnswer.off({required this.reason, this.recheckS})
    : enabled = false,
      transport = LiveMode.ws,
      ticket = '',
      wsUrl = '',
      pollUrl = '',
      head = '',
      heartbeatS = 0,
      subject = '';

  const TicketAnswer.on({
    required this.transport,
    required this.ticket,
    required this.wsUrl,
    required this.pollUrl,
    required this.head,
    required this.heartbeatS,
    required this.subject,
  }) : enabled = true,
       reason = '',
       recheckS = null;

  final bool enabled;
  final String reason;
  final num? recheckS;
  final LiveMode transport;
  final String ticket;
  final String wsUrl;
  final String pollUrl;
  final String head;
  final num heartbeatS;
  final String subject;
}

/// A 200 ticket body, read leniently. `null` = not a ticket answer (an
/// HTML fallback, JSON null, or `enabled: true` missing what is needed).
TicketAnswer? readTicket(Object? body, LiveMode mode) {
  if (body is! Map) return null;
  if (body['enabled'] == false) {
    return TicketAnswer.off(
      reason: _nonEmpty(body['reason']) ?? 'live_off',
      recheckS: _positive(body['recheck_s']),
    );
  }
  if (body['enabled'] != true) return null;
  final transport = body['transport'] == 'poll' ? LiveMode.poll : LiveMode.ws;
  final ticket = _nonEmpty(body['ticket']);
  final subject = _nonEmpty(body['subject']);
  final wsUrl = _nonEmpty(body['ws_url']) ?? '';
  final pollUrl = _nonEmpty(body['poll_url']) ?? '';
  final needed = transport == LiveMode.poll || mode == LiveMode.poll
      ? pollUrl
      : wsUrl;
  if (ticket == null || subject == null || needed.isEmpty) return null;
  final hb = body['heartbeat_s'];
  return TicketAnswer.on(
    transport: transport,
    ticket: ticket,
    wsUrl: wsUrl,
    pollUrl: pollUrl,
    head: toCursor(body['head']) ?? '',
    heartbeatS: hb is num && hb.isFinite ? hb : 0,
    subject: subject,
  );
}

/// A new event: dedupe by id, hand it to the app, then store the cursor
/// (§3.8: write it after the event is applied).
void _deliver(_Draft d, LiveEvent ev, Object? cursor, {required bool replay}) {
  if (ev.id.isEmpty) {
    d.note(EventNote(ev, replay: replay));
  } else if (!d.s.seen.contains(ev.id)) {
    d.s.seen = remember(d.s.seen, ev.id);
    d.note(EventNote(ev, replay: replay));
  }
  _storeCursor(d, cursor);
}

LiveEvent _toEvent(Map<Object?, Object?> raw) => LiveEvent(
  id: toCursor(raw['id']) ?? '',
  type: '${raw['type'] ?? ''}',
  at: '${raw['at'] ?? ''}',
  data: raw['data'],
  fetch: raw['fetch'] == true,
);

void _startPoll(_Draft d, String ticket, String url) {
  _dropSocket(d, 1000, 'poll');
  d.s
    ..phase = LivePhase.polling
    ..pollTicket = ticket
    ..pollUrl = url
    ..pollHealthy = false;
  _issuePoll(d);
}

void _issuePoll(_Draft d) {
  final ticket = d.s.pollTicket;
  final url = d.s.pollUrl;
  if (ticket == null || url == null) return;
  d.s
    ..pollGen = d.nextGen()
    ..lastPollAt = d.ctx.now;
  d.fx.add(PollEffect(d.s.pollGen, url, ticket, d.s.cursor));
}

void _openSocket(_Draft d, String ticket, String url) {
  _dropPoll(d);
  d.s
    ..phase = LivePhase.connecting
    ..wsTicket = ticket
    ..closing = null
    ..sockGen = d.nextGen();
  d.fx.add(OpenSocketEffect(d.s.sockGen, url));
  d.timer(LiveTimer.handshake, handshakeMs);
}

void _sendPing(_Draft d) {
  d.s
    ..pingN += 1
    ..awaitingPong = true;
  d.fx.add(SendEffect({'op': 'ping', 'n': d.s.pingN}));
  d.timer(LiveTimer.pong, pongMs);
}

void _switchToPoll(_Draft d) {
  d.s
    ..mode = LiveMode.poll
    ..wsProbe = false
    ..pollByServer = false
    ..wsFailures = const [];
  d.timer(LiveTimer.wsRetry, wsRetryMs);
}

/// The socket is gone. Decide what comes next (§3.10, §3.13).
void _afterSocketLoss(_Draft d, int closeCode, {required bool wasReady}) {
  final closing = d.s.closing;
  // A `closing` frame said why, but the close itself got lost: 1005 / 1006.
  final code = (closeCode == 1005 || closeCode == 1006) && closing != null
      ? closing.code
      : closeCode;
  _dropSocket(d, 1000, 'lost');
  _unhealthy(d);
  d.s.phase = LivePhase.waiting;

  if (code == 4401) {
    d.s.reason = closing?.reason ?? 'ticket';
    // New ticket at once the first time; repeated 4401s back off.
    final first = d.s.attempt == 0;
    _waitThenTicket(d, first ? 0 : _backoff(d));
    if (first) d.s.attempt = 1;
    return;
  }
  if (code == 4403) {
    _goOff(d, closing?.reason ?? 'live_off', recheckMs);
    return;
  }
  if (code == 4409) {
    _dropPoll(d);
    _rest(d);
    _resetLadder(d);
    d.clear([LiveTimer.retry]);
    d.s
      ..phase = LivePhase.replaced
      ..reason = 'replaced';
    return;
  }
  if (code == 4426) {
    _terminal(
      d,
      LivePhase.updateRequired,
      'update_required',
      const UpdateRequiredNote(null),
    );
    return;
  }

  d.s.reason = closing?.reason ?? 'closed_$code';
  if (!wasReady) {
    final recent = [
      ...d.s.wsFailures.where((t) => d.ctx.now - t < wsFailWindowMs),
      d.ctx.now,
    ];
    d.s.wsFailures = recent;
    if (d.s.wsProbe || recent.length >= wsFailsToPoll) {
      _switchToPoll(d);
      _beginTicket(d);
      return;
    }
  }
  if (code == 1012 || code == 1001) {
    _waitThenTicket(d, d.ctx.rand * restartJitterMs);
    return;
  }
  if (code == 4429) {
    final ms = math.max(
      _backoff(d),
      (tooManyStartMs * (1 - jitter + d.ctx.rand * 2 * jitter)).round(),
    );
    _waitThenTicket(d, ms);
    d.s.holdUntil = d.ctx.now + ms;
    return;
  }
  _waitThenTicket(d, _backoff(d));
}

// ---- input handlers ----

void _onTicket(_Draft d, HttpResult result) {
  final s = d.s;
  switch (result) {
    case HttpFail(:final status, :final body):
      if (_refused(d, status, body)) return;
      if (status == 429) {
        final ms = _retryAfterMs(body) ?? _backoff(d);
        _waitThenTicket(d, ms);
        s
          ..holdUntil = d.ctx.now + ms
          ..reason = 'rate_limited';
        return;
      }
      _ticketFailed(d, status == 0 ? 'network' : 'ticket_$status');
      return;
    case HttpOk(:final body):
      final answer = readTicket(body, s.mode);
      if (answer == null) {
        _ticketFailed(d, 'ticket_bad_answer');
        return;
      }
      s.ticketFailures = 0;
      if (!answer.enabled) {
        _goOff(d, answer.reason, (answer.recheckS ?? recheckMs / 1000) * 1000);
        return;
      }
      if (s.subject != answer.subject || s.cursor == null) {
        // First connect (or another subject): start from `head`; screens
        // reload over REST (§3.3).
        s
          ..subject = answer.subject
          ..seen = const [];
        _storeCursor(d, answer.head, force: true);
        d.note(const ReloadNote('fresh'));
      }
      s
        ..heartbeatMs =
            ((answer.heartbeatS > 0 ? answer.heartbeatS : defaultHeartbeatS) *
                    1000)
                .round()
        ..reason = null;

      if (answer.transport == LiveMode.poll && s.mode != LiveMode.poll) {
        // The server put this client on long-poll: ask again every 10 min.
        s.wsProbe = false;
        if (!s.pollByServer) {
          s.pollByServer = true;
          d.timer(LiveTimer.wsRetry, wsRetryMs);
        }
        _startPoll(d, answer.ticket, answer.pollUrl);
        return;
      }
      if (s.pollByServer && s.mode != LiveMode.poll) {
        s.pollByServer = false;
        d.clear([LiveTimer.wsRetry]);
      }
      if (s.mode == LiveMode.poll) {
        _startPoll(d, answer.ticket, answer.pollUrl);
      } else {
        _openSocket(d, answer.ticket, answer.wsUrl);
      }
  }
}

void _ticketFailed(_Draft d, String reason) {
  d.s
    ..ticketFailures += 1
    ..reason = reason;
  if (d.s.ticketFailures >= ticketFailsToRest) _rest(d);
  _waitThenTicket(d, _backoff(d));
}

void _onConfig(_Draft d, HttpResult result) {
  if (result case HttpFail(:final status, :final body)) {
    if (_refused(d, status, body)) return;
  }
  if (result case HttpOk(:final body) when _field(body, 'enabled') == true) {
    _beginTicket(d);
    return;
  }
  Object? body;
  if (result case HttpOk(body: final b)) body = b;
  final reason = _nonEmpty(_field(body, 'reason'));
  if (reason != null) d.s.reason = reason;
  final recheckS = _positive(_field(body, 'recheck_s'));
  _recheckIn(d, recheckS != null ? recheckS * 1000 : recheckMs);
}

Map<Object?, Object?>? _parseFrame(String data) {
  try {
    final v = jsonDecode(data);
    if (v is Map && v['t'] is String) return v;
  } on FormatException {
    // not JSON: ignored
  }
  return null;
}

void _onFrame(_Draft d, Map<Object?, Object?> frame) {
  final s = d.s;
  // Any frame proves the socket is alive.
  s
    ..lastFrameAt = d.ctx.now
    ..awaitingPong = false;
  d.clear([LiveTimer.pong]);
  d.timer(LiveTimer.idle, s.heartbeatMs + idleExtraMs);

  switch (frame['t']) {
    case 'ready':
      d.clear([LiveTimer.handshake]);
      s
        ..phase = LivePhase.replaying
        ..wsFailures = const [];
      if (s.wsProbe || s.mode == LiveMode.poll) {
        s
          ..wsProbe = false
          ..mode = LiveMode.ws;
        d.clear([LiveTimer.wsRetry]);
      }
      final subject = _nonEmpty(frame['subject']);
      if (subject != null) s.subject = subject;
      final hb = frame['heartbeat_s'];
      if (hb is num && hb > 0) {
        s.heartbeatMs = (hb * 1000).round();
        d.timer(LiveTimer.idle, s.heartbeatMs + idleExtraMs);
      }
      _setClock(d, frame['server_time']);
      d.timer(LiveTimer.stable, stableMs);
    case 'ev':
      _deliver(
        d,
        _toEvent(frame),
        frame['cursor'],
        replay: s.phase != LivePhase.synced,
      );
    case 'synced':
      _storeCursor(d, frame['cursor']);
      if (s.phase != LivePhase.synced) {
        s.phase = LivePhase.synced;
        _healthy(d);
        final replayed = frame['replayed'];
        d.note(SyncedNote(replayed is num ? replayed.toInt() : 0, LiveMode.ws));
      }
    case 'resync':
      _storeCursor(d, frame['cursor'], force: true);
      d.note(ReloadNote(_nonEmpty(frame['reason']) ?? 'resync'));
      if (s.phase != LivePhase.synced) {
        s.phase = LivePhase.synced;
        _healthy(d);
      }
    case 'typing':
      final expires = frame['expires_in'];
      d.note(
        TypingNote(
          room: '${frame['room'] ?? ''}',
          by: TypingBy.fromJson(frame['by']),
          on: frame['state'] == 'on',
          expiresIn: expires is num && expires > 0 ? expires.toInt() : 6,
        ),
      );
    case 'hb':
      _setClock(d, frame['server_time']);
      _storeCursor(d, frame['cursor']);
    case 'error':
      d.note(ServerErrorNote('${frame['code']}', '${frame['detail'] ?? ''}'));
    case 'closing':
      final code = frame['code'];
      s.closing = (
        code: code is num ? code.toInt() : 1006,
        reason: '${frame['reason'] ?? ''}',
      );
    default:
      // `pong` and unknown frames: nothing more.
      break;
  }
}

void _onPoll(_Draft d, HttpResult result) {
  final s = d.s..pollGen = 0;
  switch (result) {
    case HttpFail(:final status, :final body):
      final code = _code(body);
      if (status == 401) {
        // Old or bad ticket: a new one, at once the first time, then back
        // off on repeated 401s with no good poll between.
        if (s.pollHealthy) {
          s.pollHealthy = false;
          _unhealthy(d);
        }
        s
          ..pollTicket = null
          ..reason = code ?? 'ticket';
        final first = s.attempt == 0;
        _waitThenTicket(d, first ? 0 : _backoff(d));
        if (first) s.attempt = 1;
        return;
      }
      if (status == 403) {
        _goOff(d, code ?? 'live_off', recheckMs);
        return;
      }
      if (status == 426) {
        _terminal(
          d,
          LivePhase.updateRequired,
          'update_required',
          UpdateRequiredNote(body),
        );
        return;
      }
      if (status == 429) {
        d.timer(
          LiveTimer.pollNext,
          _retryAfterMs(body) ?? math.max(pollGapMs, _backoff(d)),
        );
        return;
      }
      _pollFailed(d, status == 0 ? 'network' : 'poll_$status');
      return;
    case HttpOk(:final body):
      if (body is! Map) {
        _pollFailed(d, 'poll_bad_answer');
        return;
      }
      _setClock(d, body['server_time']);
      final nextTicket = _nonEmpty(body['next_ticket']);
      if (nextTicket != null) s.pollTicket = nextTicket;
      final resync = body['resync'] == true;
      final rawEvents = body['events'];
      final events = !resync && rawEvents is List
          ? rawEvents.whereType<Map<Object?, Object?>>().toList()
          : const <Map<Object?, Object?>>[];
      if (resync) {
        _storeCursor(d, body['cursor'], force: true);
        d.note(ReloadNote(_nonEmpty(body['reason']) ?? 'resync'));
      } else {
        final first = !s.pollHealthy;
        for (final ev in events) {
          _deliver(d, _toEvent(ev), null, replay: first);
        }
        _storeCursor(d, body['cursor']);
      }
      s
        ..attempt = 0
        ..reason = null;
      if (!s.pollHealthy) {
        s.pollHealthy = true;
        _healthy(d);
        d.note(SyncedNote(events.length, LiveMode.poll));
      }
      final gap = pollGapMs - (d.ctx.now - s.lastPollAt);
      if (gap > 0) {
        d.timer(LiveTimer.pollNext, gap);
      } else {
        _issuePoll(d);
      }
  }
}

void _pollFailed(_Draft d, String reason) {
  final s = d.s;
  if (s.pollHealthy) {
    s.pollHealthy = false;
    _unhealthy(d);
  }
  s
    ..reason = reason
    ..pollTicket = null;
  _waitThenTicket(d, _backoff(d));
}

void _onTimer(_Draft d, LiveTimer name) {
  final s = d.s;
  switch (name) {
    case LiveTimer.retry:
      if (s.phase == LivePhase.waiting) _beginTicket(d);
    case LiveTimer.stable:
      if (s.phase == LivePhase.replaying || s.phase == LivePhase.synced) {
        s.attempt = 0;
      }
    case LiveTimer.handshake:
      if (s.phase == LivePhase.connecting) {
        _afterSocketLoss(d, 4408, wasReady: false);
      }
    case LiveTimer.idle:
      if ((s.phase == LivePhase.replaying || s.phase == LivePhase.synced) &&
          !s.awaitingPong) {
        _sendPing(d);
      }
    case LiveTimer.pong:
      if (s.awaitingPong && s.phase.isSocket) {
        _afterSocketLoss(d, 1006, wasReady: true);
      }
    case LiveTimer.recheck:
      if (s.phase == LivePhase.off) {
        s.configGen = d.nextGen();
        d.fx.add(FetchConfigEffect(s.configGen));
      }
    case LiveTimer.wsRetry:
      if (s.mode == LiveMode.poll) {
        // The ladder's 10-minute retry: one socket try.
        s
          ..mode = LiveMode.ws
          ..wsProbe = true;
        if (s.phase == LivePhase.polling) {
          _dropPoll(d);
          _unhealthy(d);
          _beginTicket(d);
        }
      } else if (s.pollByServer) {
        // Server-directed long-poll: a fresh ticket decides (no probe).
        s.pollByServer = false;
        if (s.phase == LivePhase.polling) {
          _dropPoll(d);
          _unhealthy(d);
          _beginTicket(d);
        }
      }
    case LiveTimer.grace:
      if (s.phase != LivePhase.synced &&
          !(s.phase == LivePhase.polling && s.pollHealthy)) {
        s
          ..stretch = false
          ..downSince = null;
      }
    case LiveTimer.pollNext:
      if (s.phase == LivePhase.polling && s.pollGen == 0) _issuePoll(d);
  }
}

/// One step of the machine. Never changes [state].
StepResult step(LiveState state, LiveInput input, StepContext ctx) {
  final d = _Draft(state.copy(), ctx);
  final s = d.s;

  switch (input) {
    case StartInput(:final stored):
      // Allowed from idle and after a terminal phase.
      if (s.phase != LivePhase.idle && !s.phase.isTerminal) break;
      if (stored != null &&
          stored.subject.isNotEmpty &&
          stored.cursor.isNotEmpty) {
        s
          ..subject = stored.subject
          ..cursor = stored.cursor;
      }
      if (s.phase.isTerminal) {
        // A new session or an accepted notice: nothing to carry on.
        s
          ..attempt = 0
          ..ticketFailures = 0
          ..holdUntil = 0
          ..retryAt = 0
          ..offUntil = 0;
      }
      // After a pause: live-off keeps its recheck time, and a rate-limit
      // hold or backoff wait keeps its deadline; the backoff step goes on
      // (a fresh client has attempt 0 anyway).
      if (s.offUntil > ctx.now) {
        s.phase = LivePhase.off;
        _recheckIn(d, s.offUntil - ctx.now);
        break;
      }
      final waitMs = math.max(s.holdUntil, s.retryAt) - ctx.now;
      if (waitMs > 0) {
        _waitThenTicket(d, waitMs);
        break;
      }
      s.reason = null;
      _beginTicket(d);

    case StopInput(:final forget):
      final wasOff = s.phase == LivePhase.off;
      final wasWaiting = s.phase == LivePhase.waiting;
      _dropSocket(d, 1000, 'stop');
      _dropPoll(d);
      d.clear(LiveTimer.values);
      _resetLadder(d);
      s
        ..phase = LivePhase.idle
        ..stretch = false
        ..downSince = null
        ..ticketGen = 0
        ..configGen = 0
        ..typingAt = const {};
      if (!wasOff) s.offUntil = 0;
      if (!wasWaiting) s.retryAt = 0;
      if (forget) {
        s
          ..attempt = 0
          ..ticketFailures = 0
          ..holdUntil = 0
          ..retryAt = 0
          ..offUntil = 0
          ..reason = null;
      }

    case TicketResultInput(:final gen, :final result):
      if (s.phase != LivePhase.ticketing || gen != s.ticketGen) break;
      s.ticketGen = 0;
      _onTicket(d, result);

    case ConfigResultInput(:final gen, :final result):
      if (s.phase != LivePhase.off || gen != s.configGen) break;
      s.configGen = 0;
      _onConfig(d, result);

    case SocketOpenInput(:final gen):
      final ticket = s.wsTicket;
      if (gen != s.sockGen || s.phase != LivePhase.connecting) break;
      if (ticket == null) break;
      d.fx.add(
        SendEffect({
          'op': 'auth',
          'ticket': ticket,
          'cursor': s.cursor,
          'client': s.client.toJson(),
        }),
      );
      s.wsTicket = null; // single use (§3.3)

    case SocketMessageInput(:final gen, :final data):
      if (gen != s.sockGen || !s.phase.isSocket) break;
      final frame = _parseFrame(data);
      if (frame != null) _onFrame(d, frame);

    case SocketCloseInput(:final gen, :final code):
      if (gen != s.sockGen || !s.phase.isSocket) break;
      s.sockGen = 0; // already closed: no close effect
      _afterSocketLoss(d, code, wasReady: s.phase != LivePhase.connecting);

    case PollResultInput(:final gen, :final result):
      if (gen != s.pollGen || s.phase != LivePhase.polling) break;
      _onPoll(d, result);

    case TimerInput(:final name):
      _onTimer(d, name);

    case VisibleInput():
      if (s.phase == LivePhase.replaced) {
        s.reason = null;
        _beginTicket(d); // one try (§3.10 4409)
      } else if (s.phase == LivePhase.waiting) {
        // Early ticket, except inside a rate-limit wait.
        if (ctx.now >= s.holdUntil) _beginTicket(d);
      } else if ((s.phase == LivePhase.synced ||
              s.phase == LivePhase.replaying) &&
          !s.awaitingPong &&
          ctx.now - s.lastFrameAt >= s.heartbeatMs + idleExtraMs) {
        // Paused apps run no timers: probe the socket now (§3.10).
        _sendPing(d);
      }

    case WakeInput():
      if (s.phase == LivePhase.waiting) {
        if (ctx.now >= s.holdUntil) _beginTicket(d);
      } else if (s.phase.isSocket) {
        // Reconnect at once and resume from the cursor; not a failed open.
        _dropSocket(d, 1000, 'wake');
        _unhealthy(d);
        _beginTicket(d);
      } else if (s.phase == LivePhase.polling && s.pollGen != 0) {
        _dropPoll(d);
        _unhealthy(d);
        _beginTicket(d);
      }

    case RewindInput(:final stored):
      if (stored != null &&
          stored.subject.isNotEmpty &&
          stored.cursor.isNotEmpty) {
        s
          ..subject = stored.subject
          ..cursor = stored.cursor;
      } else {
        // Nothing stored: the next ticket takes `head` and says `fresh`.
        s.cursor = null;
      }
      s.seen = const [];
      if (s.phase.isSocket) {
        // The server replays from the cursor the socket's auth carried:
        // only a new socket starts from the rewound one.
        _dropSocket(d, 1000, 'rewind');
        _unhealthy(d);
        _beginTicket(d);
      } else if (s.phase == LivePhase.polling && s.pollGen != 0) {
        // A poll in flight would move the cursor past the rewind.
        _dropPoll(d);
        _unhealthy(d);
        _beginTicket(d);
      }
    // Idle, waiting, off, ticketing or between two polls: the next
    // connection or poll uses the rewound cursor.

    case TypingInput(:final room, :final on):
      if (!(s.phase == LivePhase.synced || s.phase == LivePhase.replaying) ||
          s.sockGen == 0) {
        break;
      }
      // Forget rooms whose last `on` is older than the 2 s gap.
      final fresh = <String, int>{
        for (final e in s.typingAt.entries)
          if (ctx.now - e.value < typingOnGapMs) e.key: e.value,
      };
      if (fresh.length != s.typingAt.length) s.typingAt = fresh;
      final last = s.typingAt[room];
      if (on) {
        if (last != null && ctx.now - last < typingOnGapMs) break;
        s.typingAt = {...s.typingAt, room: ctx.now};
      }
      // `off` keeps the last `on` time: the server's 2 s window does not
      // reset on `off`.
      d.fx.add(
        SendEffect({'op': 'typing', 'room': room, 'state': on ? 'on' : 'off'}),
      );

    case ConsentAcceptedInput():
      if (s.phase == LivePhase.consentRequired) {
        s.reason = null;
        _beginTicket(d);
      }

    case FaultInput():
      if (s.phase == LivePhase.idle ||
          s.phase.isTerminal ||
          s.phase == LivePhase.replaced) {
        break;
      }
      if (s.phase == LivePhase.off) {
        _recheckIn(d, recheckMs);
        break;
      }
      _dropSocket(d, 1000, 'fault');
      _dropPoll(d);
      _unhealthy(d);
      s.reason = 'client_error';
      _waitThenTicket(d, _backoff(d));
  }

  return (state: s, effects: d.fx);
}
