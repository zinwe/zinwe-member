import 'dart:async';
import 'dart:convert';

import 'machine.dart';
import 'types.dart';

/// Cancels one long-poll request.
final class LiveAbort {
  bool _aborted = false;
  final List<void Function()> _listeners = [];

  bool get aborted => _aborted;

  void abort() {
    if (_aborted) return;
    _aborted = true;
    for (final l in List.of(_listeners)) {
      l();
    }
    _listeners.clear();
  }

  void onAbort(void Function() listener) {
    if (_aborted) {
      listener();
    } else {
      _listeners.add(listener);
    }
  }
}

/// The parts of a socket the driver uses.
abstract interface class LiveSocket {
  void send(String data);
  void close(int code, String reason);
}

/// What a socket tells the driver. Called at most once each for open and
/// close, any number of times for messages, never after the driver closed
/// the socket itself.
final class LiveSocketHandlers {
  const LiveSocketHandlers({
    required this.onOpen,
    required this.onMessage,
    required this.onClose,
  });

  final void Function() onOpen;
  final void Function(String data) onMessage;
  final void Function(int code) onClose;
}

/// Everything outside the machine: HTTP, the socket, timers, storage, the
/// clock. Tests use `FakeLiveServer.deps()`; the app uses `IoLiveDeps`.
abstract interface class LiveDeps {
  /// `POST /api/live/ticket/` with the app's own token. Never throws: a
  /// network failure is `HttpFail(0)`.
  Future<HttpResult> requestTicket();

  /// `GET /api/live/config/`.
  Future<HttpResult> requestConfig();

  /// `GET <poll_url>?after=<cursor>&wait=25` with `Authorization: Live`.
  Future<HttpResult> poll(
    String url,
    String ticket,
    String? after,
    LiveAbort abort,
  );

  LiveSocket openSocket(String url, LiveSocketHandlers handlers);

  /// The cursor kept from the last run. Synchronous: the store is loaded
  /// before the client starts.
  StoredCursor? loadCursor();
  void saveCursor(StoredCursor value);

  Object setTimer(void Function() fn, int ms);
  void clearTimer(Object handle);
  int now();
  double random();
}

typedef LiveListener = void Function(LiveNote note);
typedef LiveStatusListener = void Function(LiveStatus status);

final class _SocketSlot {
  _SocketSlot(this.gen);
  final int gen;
  LiveSocket? sock;
  bool detached = false;
}

/// Live channel driver: runs the pure machine against real (or fake)
/// transports. A port of the web client's `client.ts`.
final class LiveClient {
  LiveClient(this._deps, LiveClientInfo client, {this.onInternalError})
    : _state = LiveState(client) {
    _lastStatus = statusOf(_state);
  }

  final LiveDeps _deps;

  /// Told when a step or an effect throws (the machine recovers on its own).
  /// Never given a token or a body.
  final void Function(Object error, StackTrace stack)? onInternalError;

  LiveState _state;
  late LiveStatus _lastStatus;
  final Set<LiveListener> _listeners = {};
  final Set<LiveStatusListener> _statusListeners = {};
  final Map<LiveTimer, Object> _timers = {};
  _SocketSlot? _socket;
  LiveAbort? _pollAbort;
  final List<LiveInput> _queue = [];
  bool _running = false;

  /// Connect (ticket → socket or long-poll). Safe again after [stop] or a
  /// terminal phase.
  void start() {
    StoredCursor? stored;
    try {
      stored = _deps.loadCursor();
    } on Object {
      stored = null;
    }
    _dispatch(StartInput(stored));
  }

  /// Disconnect. A later [start] still honours a rate-limit hold, a backoff
  /// wait or live-off's recheck that was pending (an app pause must not
  /// turn into a ticket at every foreground). [forget] drops them too: use
  /// it when the session ends.
  void stop({bool forget = false}) => _dispatch(StopInput(forget: forget));

  /// App in the foreground: one new ticket after 4409, reconnect now if
  /// waiting, probe a quiet socket.
  void visible() => _dispatch(const VisibleInput());

  /// Network back or woke: reconnect at once, resume from the cursor.
  void wake() => _dispatch(const WakeInput());

  /// Back to the store's cursor (null: none held) after a store reset or a
  /// batch that rolled back (L78(2)); reconnects at once while connected.
  void rewind(StoredCursor? stored) => _dispatch(RewindInput(stored));

  /// Typing in room `g<id>`, `a<member id>` or `t<task id>` (§3.9).
  void typing(String room, {required bool on}) =>
      _dispatch(TypingInput(room, on: on));

  /// The member accepted the notice: try live again.
  void consentAccepted() => _dispatch(const ConsentAcceptedInput());

  /// Events, reloads, typing, sign-out / update / consent signals.
  void Function() on(LiveListener listener) {
    _listeners.add(listener);
    return () => _listeners.remove(listener);
  }

  /// Status changes (phase, transport, whether polls may stretch).
  void Function() onStatus(LiveStatusListener listener) {
    _statusListeners.add(listener);
    return () => _statusListeners.remove(listener);
  }

  LiveStatus get status => _lastStatus;

  /// Server time now in ms (for Undo countdowns, §3.8).
  int serverNow() => serverNowOf(_state.clock, _deps.now());

  ServerClock? get clock => _state.clock;

  /// Feed one input through the machine. Inputs raised while effects run
  /// are queued, so steps never interleave. A throw never escapes: it feeds
  /// a [FaultInput] instead, which backs off and takes a new ticket.
  void _dispatch(LiveInput input) {
    _queue.add(input);
    if (_running) return;
    _running = true;
    try {
      while (_queue.isNotEmpty) {
        final next = _queue.removeAt(0);
        StepResult result;
        try {
          result = step(
            _state,
            next,
            StepContext(now: _deps.now(), rand: _deps.random()),
          );
        } on Object catch (e, st) {
          onInternalError?.call(e, st);
          if (next is! FaultInput) _queue.add(const FaultInput());
          continue;
        }
        _state = result.state;
        var failed = false;
        for (final fx in result.effects) {
          try {
            _run(fx);
          } on Object catch (e, st) {
            onInternalError?.call(e, st);
            failed = true;
          }
        }
        if (failed && next is! FaultInput) _queue.add(const FaultInput());
        final status = statusOf(_state);
        if (status != _lastStatus) {
          _lastStatus = status;
          for (final l in List.of(_statusListeners)) {
            _safe(() => l(status));
          }
        }
      }
    } finally {
      _running = false;
    }
  }

  void _safe(void Function() fn) {
    try {
      fn();
    } on Object catch (e, st) {
      // A listener's bug must not stop the channel.
      onInternalError?.call(e, st);
    }
  }

  void _run(LiveEffect fx) {
    switch (fx) {
      case FetchTicketEffect(:final gen):
        unawaited(
          _deps.requestTicket().then(
            (r) => _dispatch(TicketResultInput(gen, r)),
            onError: (Object _) =>
                _dispatch(TicketResultInput(gen, const HttpFail(0))),
          ),
        );
      case FetchConfigEffect(:final gen):
        unawaited(
          _deps.requestConfig().then(
            (r) => _dispatch(ConfigResultInput(gen, r)),
            onError: (Object _) =>
                _dispatch(ConfigResultInput(gen, const HttpFail(0))),
          ),
        );
      case OpenSocketEffect(:final gen, :final url):
        _closeSocket(1000, 'replaced_by_client');
        final slot = _SocketSlot(gen);
        _socket = slot;
        try {
          slot.sock = _deps.openSocket(
            url,
            LiveSocketHandlers(
              onOpen: () {
                if (!slot.detached) _dispatch(SocketOpenInput(gen));
              },
              onMessage: (data) {
                if (!slot.detached) _dispatch(SocketMessageInput(gen, data));
              },
              onClose: (code) {
                if (slot.detached) return;
                slot.detached = true;
                if (identical(_socket, slot)) _socket = null;
                _dispatch(SocketCloseInput(gen, code));
              },
            ),
          );
        } on Object {
          slot.detached = true;
          if (identical(_socket, slot)) _socket = null;
          scheduleMicrotask(() => _dispatch(SocketCloseInput(gen, 1006)));
        }
      case SendEffect(:final frame):
        try {
          _socket?.sock?.send(jsonEncode(frame));
        } on Object {
          // The close event handles a dead socket.
        }
      case CloseSocketEffect(:final code, :final reason):
        _closeSocket(code, reason);
      case PollEffect(:final gen, :final url, :final ticket, :final after):
        _pollAbort?.abort();
        final abort = LiveAbort();
        _pollAbort = abort;
        unawaited(
          _deps
              .poll(url, ticket, after, abort)
              .then(
                (r) {
                  if (!abort.aborted) _dispatch(PollResultInput(gen, r));
                },
                onError: (Object _) {
                  if (!abort.aborted) {
                    _dispatch(PollResultInput(gen, const HttpFail(0)));
                  }
                },
              ),
        );
      case AbortPollEffect():
        _pollAbort?.abort();
        _pollAbort = null;
      case SetTimerEffect(:final name, :final ms):
        final old = _timers[name];
        if (old != null) _deps.clearTimer(old);
        late final Object handle;
        handle = _deps.setTimer(() {
          if (identical(_timers[name], handle)) _timers.remove(name);
          _dispatch(TimerInput(name));
        }, ms);
        _timers[name] = handle;
      case ClearTimerEffect(:final name):
        final old = _timers.remove(name);
        if (old != null) _deps.clearTimer(old);
      case StoreCursorEffect(:final value):
        try {
          _deps.saveCursor(value);
        } on Object {
          // Storage blocked: the in-memory cursor still works for this run.
        }
      case NotifyEffect(:final note):
        for (final l in List.of(_listeners)) {
          _safe(() => l(note));
        }
    }
  }

  void _closeSocket(int code, String reason) {
    final current = _socket;
    if (current == null) return;
    _socket = null;
    current.detached = true;
    try {
      current.sock?.close(code, reason);
    } on Object {
      // already closed
    }
  }
}
