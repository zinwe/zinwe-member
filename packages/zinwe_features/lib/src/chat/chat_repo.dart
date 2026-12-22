import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_core/zinwe_core.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

import 'chat_models.dart';

/// What a chat allows on its lines (member-api C5–C7, A2): team chats take
/// replies and let a member edit (15 minutes) or delete an own line; the
/// admin chat has none of these.
@immutable
final class ChatAbilities {
  const ChatAbilities({
    this.reply = false,
    this.edit = false,
    this.delete = false,
  });

  final bool reply;
  final bool edit;
  final bool delete;

  /// C6: an own line can be edited for 15 minutes.
  static const Duration editWindow = Duration(minutes: 15);
}

/// What the chat screens read and do. The app gets [StoreChatRepo] (the
/// offline store, the outbox and the live channel); tests give a fake.
abstract interface class ChatRepo {
  /// Pinned first, then the newest line first (the store's order).
  Stream<List<ChatSummary>> watchChats();

  /// Oldest first; lines still in the outbox at the end.
  Stream<List<ChatLineView>> watchThread(String key);

  /// Names typing in [key] now.
  Stream<List<String>> watchTyping(String key);

  /// What [key] allows on its lines.
  ChatAbilities abilities(String key);

  /// The thread is on screen (§6.3.5): lines after the newest one held.
  Future<void> opened(String key);

  /// The thread left the screen.
  void closed(String key);

  /// An older page; the number of lines it brought (0 = the start).
  Future<int> loadOlder(String key);

  /// Queued in the outbox: shows at once with a clock.
  Future<void> send(String key, String body, {int? replyTo});

  /// "Not sent · Tap to retry".
  Future<void> retry(String clientRef);
  Future<void> edit(String key, int lineId, String body);
  Future<void> delete(String key, int lineId);
  Future<void> markRead(String key);
  Future<void> setMuted(String key, {required bool muted});
  Future<void> setPinned(String key, {required bool pinned});

  /// `on` at the first keystroke and every 4 s, `off` on send or clear
  /// (core §3.9); the live client paces it.
  void typing(String key, {required bool on});
  Future<String> draft(String key);
  Future<void> saveDraft(String key, String text);
}

/// The repo the chat screens use. Null until the store is open.
final chatRepoProvider = Provider<ChatRepo?>((ref) {
  final store = ref.watch(localStoreProvider);
  final outbox = ref.watch(outboxProvider);
  if (store == null || outbox == null) return null;
  return StoreChatRepo(
    store: store,
    outbox: outbox,
    api: ref.watch(memberChatApiProvider),
    live: ref.watch(liveClientProvider),
    engine: ref.watch(syncEngineProvider),
  );
});

Map<String, Object?> _json(String text) {
  try {
    final v = jsonDecode(text);
    return v is Map<String, Object?> ? v : const {};
  } on FormatException {
    return const {};
  }
}

DateTime _micros(int us) =>
    DateTime.fromMicrosecondsSinceEpoch(us, isUtc: true).toLocal();

/// [ChatRepo] over the member's offline store (MB5a), outbox (MB5b) and
/// live channel (MB4). Edits, deletes and flags are written to the store
/// from the answer, so they show with the live channel off too.
final class StoreChatRepo implements ChatRepo {
  StoreChatRepo({
    required this.store,
    required this.outbox,
    required this.api,
    this.live,
    this.engine,
  });

  final LocalStore store;
  final Outbox outbox;
  final MemberChatApi api;

  /// Null in tests: no typing frames.
  final LiveClient? live;

  /// Null in tests: no REST catch-up when a thread opens.
  final SyncEngine? engine;

  static const String admin = MemberChatSource.admin;

  static int? _groupId(String key) =>
      key.startsWith('g') ? int.tryParse(key.substring(1)) : null;

  Future<int?> _self() async =>
      int.tryParse(await store.kvGet(StoreKeys.selfId) ?? '');

  /// Server time now (µs) for a REST copy (R2), from the stored offset.
  Future<int> _serverNowMicros() async {
    final offset =
        int.tryParse(await store.kvGet(StoreKeys.serverOffsetMs) ?? '') ?? 0;
    return (DateTime.now().millisecondsSinceEpoch + offset) * 1000;
  }

  @override
  ChatAbilities abilities(String key) => _groupId(key) == null
      ? const ChatAbilities()
      : const ChatAbilities(reply: true, edit: true, delete: true);

  @override
  Future<void> opened(String key) async {
    final e = engine;
    if (e == null) return;
    try {
      await e.openThreadSync(key);
    } on Object catch (err) {
      // Offline or refused: the held lines stay on screen; live or the next
      // open catches up. Type only, never a body.
      debugPrint('zinwe chat: ${describeStoreError(err)}');
    }
  }

  @override
  void closed(String key) {
    final e = engine;
    if (e != null && e.openThread == key) e.openThread = null;
  }

  @override
  Future<int> loadOlder(String key) async {
    final e = engine;
    if (e == null) return 0;
    try {
      return await e.loadOlder(key);
    } on Object catch (err) {
      debugPrint('zinwe chat: ${describeStoreError(err)}');
      return 0;
    }
  }

  @override
  Stream<List<ChatSummary>> watchChats() =>
      store.watchConversations().map((rows) => [for (final r in rows) _row(r)]);

  ChatSummary _row(ConversationRow r) {
    final last = _json(r.lastJson ?? '{}');
    final lastAt = LocalStore.lastLineAt(r);
    final by = '${last['by'] ?? ''}';
    final text = '${last['text'] ?? last['body'] ?? ''}';
    return ChatSummary(
      key: r.key,
      title: r.title.isNotEmpty
          ? r.title
          : (r.key == admin ? 'Admin chat' : 'Chat'),
      group: r.kind == 'group',
      admin: r.key == admin,
      unread: r.unread,
      muted: r.muted,
      pinned: r.pinned,
      lastText: by.isNotEmpty && r.kind == 'group' ? '$by: $text' : text,
      lastAt: lastAt > 0 ? _micros(lastAt) : null,
    );
  }

  @override
  Stream<List<ChatLineView>> watchThread(String key) {
    late StreamController<List<ChatLineView>> out;
    List<LineRow>? lines;
    List<PendingLineRow>? pending;
    int? self;
    final subs = <StreamSubscription<Object?>>[];
    void emit() {
      final l = lines;
      final p = pending;
      if (l == null || p == null || out.isClosed) return;
      out.add([
        for (final row in l.reversed) _line(key, row, self),
        for (final row in p) _pending(row),
      ]);
    }

    out = StreamController<List<ChatLineView>>(
      onListen: () async {
        self = await _self();
        subs
          ..add(
            store.watchLines(key).listen((v) {
              lines = v;
              emit();
            }, onError: out.addError),
          )
          ..add(
            store.watchPendingLines(key).listen((v) {
              pending = v;
              emit();
            }, onError: out.addError),
          );
      },
      onCancel: () async {
        for (final s in subs) {
          await s.cancel();
        }
        await out.close();
      },
    );
    return out.stream;
  }

  ChatLineView _line(String key, LineRow row, int? self) {
    final j = _json(row.json);
    if (key == admin) {
      // An admin chat line (A1): `sender` owner / member.
      final mine = j['sender'] == 'member';
      return ChatLineView(
        id: row.id,
        body: row.deleted ? '' : '${j['body'] ?? j['title'] ?? row.body}',
        at: _micros(row.at),
        mine: mine,
        sender: mine ? '' : 'Admin',
        state: mine && j['read_by_owner'] == true
            ? ZinweLineState.seen
            : ZinweLineState.sent,
        edited: row.editedAt != null,
        deleted: row.deleted,
      );
    }
    final line = ChatLine.fromJson(j);
    final mine = self != null && line.by?.memberId == self;
    final seen = line.seenBy.where((s) => s.memberId != self).length;
    final reply = line.replyTo;
    return ChatLineView(
      id: row.id,
      body: row.deleted ? '' : line.body,
      at: _micros(row.at),
      mine: mine,
      sender: line.by?.name ?? '',
      state: mine && seen > 0 ? ZinweLineState.seen : ZinweLineState.sent,
      seenBy: mine ? seen : 0,
      edited: line.edited || row.editedAt != null,
      deleted: row.deleted || line.deleted,
      replyAuthor: reply?.by?.name,
      replyText: reply?.body,
    );
  }

  ChatLineView _pending(PendingLineRow row) => ChatLineView(
    clientRef: row.clientRef,
    body: row.body,
    at: _micros(row.createdAt),
    mine: true,
    state: row.state == 'failed'
        ? ZinweLineState.failed
        : ZinweLineState.sending,
  );

  @override
  Stream<List<String>> watchTyping(String key) {
    late StreamController<List<String>> out;
    final names = <String, Timer>{};
    void Function()? off;
    String? room;
    void emit() {
      if (!out.isClosed) out.add(names.keys.toList());
    }

    out = StreamController<List<String>>(
      onListen: () async {
        final client = live;
        if (client == null) return emit();
        room = key == admin ? 'a${await _self() ?? 0}' : key;
        off = client.on((note) {
          if (note is! TypingNote || note.room != room) return;
          final name = note.by.name;
          names.remove(name)?.cancel();
          if (note.on) {
            names[name] = Timer(Duration(seconds: note.expiresIn), () {
              names.remove(name);
              emit();
            });
          }
          emit();
        });
        emit();
      },
      onCancel: () async {
        off?.call();
        for (final t in names.values) {
          t.cancel();
        }
        await out.close();
      },
    );
    return out.stream;
  }

  @override
  Future<void> send(String key, String body, {int? replyTo}) =>
      outbox.sendLine(key, body, replyTo: replyTo);

  @override
  Future<void> retry(String clientRef) async {
    for (final op in await outbox.ops()) {
      if (op.idempotency == clientRef) await outbox.retry(op.opId);
    }
  }

  @override
  Future<void> edit(String key, int lineId, String body) async {
    final id = _groupId(key);
    if (id == null) throw UnsupportedError('No edits in this chat');
    final json = await api.editJson(id, lineId, body);
    // A REST copy holds max(at, edited_at): the edit wins over the old text.
    await store.putChatLine(key, json);
  }

  @override
  Future<void> delete(String key, int lineId) async {
    final id = _groupId(key);
    if (id == null) throw UnsupportedError('No deletes in this chat');
    await api.deleteLineJson(id, lineId);
    await store.deleteChatLine(key, lineId);
  }

  @override
  Future<void> markRead(String key) async {
    try {
      final id = _groupId(key);
      if (id != null) {
        await api.markRead(id);
      } else if (key == admin) {
        await api.markAdminRead();
      }
    } on ApiError {
      // Read marks catch up with the next one.
    }
  }

  @override
  Future<void> setMuted(String key, {required bool muted}) =>
      _flags(key, muted: muted);

  @override
  Future<void> setPinned(String key, {required bool pinned}) =>
      _flags(key, pinned: pinned);

  Future<void> _flags(String key, {bool? muted, bool? pinned}) async {
    final id = _groupId(key);
    if (id == null) return;
    final json = await api.setFlagsJson(id, muted: muted, pinned: pinned);
    await store.putConversation(key, json, at: await _serverNowMicros());
  }

  @override
  void typing(String key, {required bool on}) {
    final client = live;
    if (client == null) return;
    if (key == admin) {
      unawaited(
        _self().then((self) {
          if (self != null) client.typing('a$self', on: on);
        }),
      );
    } else {
      client.typing(key, on: on);
    }
  }

  @override
  Future<String> draft(String key) async => await store.draft(key) ?? '';

  @override
  Future<void> saveDraft(String key, String text) => store.setDraft(key, text);
}
