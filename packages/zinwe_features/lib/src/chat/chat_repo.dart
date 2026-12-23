import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_core/zinwe_core.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

import 'chat_models.dart';

/// Chat keys the screens know by name.
abstract final class ChatRepoKeys {
  /// The member's chat with the owner.
  static const String admin = 'admin';
}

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

  /// For the chat list: chat key → the names typing there now.
  Stream<Map<String, List<String>>> watchTypingAll();

  /// What [key] allows on its lines.
  ChatAbilities abilities(String key);

  /// The thread is on screen (§6.3.5): lines after the newest one held.
  Future<void> opened(String key);

  /// The thread left the screen.
  void closed(String key);

  /// An older page; the number of lines it brought (0 = the start). Throws
  /// when the page could not be read (offline), so the screen can try again
  /// later instead of deciding it reached the start (a1c #8).
  Future<int> loadOlder(String key);

  /// The server's clock now (the 15-minute edit window counts on it, not on
  /// the phone's, a1c #22).
  Future<DateTime> serverNow();

  /// Queued in the outbox: shows at once with a clock.
  Future<void> send(String key, String body, {int? replyTo});

  /// Queued: a Drive file already shared in the company (`/drive`), sent
  /// as `file_ref` (member-api C5 / A2; the server attaches a copy).
  Future<void> sendDriveFile(String key, ChatFile file, {String body = ''});

  /// "Not sent · Tap to retry".
  Future<void> retry(String clientRef);
  Future<void> edit(String key, int lineId, String body);
  Future<void> delete(String key, int lineId);

  /// Marks [key] read on the server and, once it answers, here: the unread
  /// count goes to 0 with the live channel off too (a1c #5, #20).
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
      rethrow;
    }
  }

  @override
  Future<DateTime> serverNow() async => DateTime.fromMicrosecondsSinceEpoch(
    await _serverNowMicros(),
    isUtc: true,
  );

  /// [newest] is the newest line held for the chat, if any: when it is the
  /// list's last line, it says whether that line is mine and was seen
  /// (ConversationJSON `last` names the writer by first name only).
  ChatSummary _row(ConversationRow r, int? self, LineRow? newest) {
    final last = _json(r.lastJson ?? '{}');
    final lastAt = LocalStore.lastLineAt(r);
    final by = '${last['by'] ?? ''}';
    final text = '${last['text'] ?? last['body'] ?? ''}';
    var mine = false;
    var seen = false;
    if (newest != null &&
        !newest.deleted &&
        self != null &&
        newest.at >= lastAt) {
      final line = _json(newest.json);
      final writer = line['by'];
      final id = writer is Map ? writer['member_id'] : null;
      mine = id is num && id.toInt() == self;
      final seenBy = line['seen_by'];
      seen =
          mine &&
          seenBy is List &&
          seenBy.any((s) => s is Map && s['member_id'] != self);
    }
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
      lastText: !mine && by.isNotEmpty && r.kind == 'group'
          ? '$by: $text'
          : text,
      lastMine: mine,
      lastSeen: seen,
      lastAt: lastAt > 0 ? _micros(lastAt) : null,
    );
  }

  @override
  Stream<List<ChatSummary>> watchChats() async* {
    final self = await _self();
    yield* store.watchConversations().asyncMap(
      (rows) async => [
        for (final r in rows)
          _row(r, self, (await store.lines(r.key, limit: 1)).firstOrNull),
      ],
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
      // An admin chat line (A1): `sender` owner / member. Its `edited_at`
      // only says which copy wins (a task card's title, a file's state):
      // admin lines never show "Edited" (L10, a1c #7).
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
        deleted: row.deleted,
        file: row.deleted ? null : _file(j['file']),
      );
    }
    if (row.deleted) return _deletedLine(row, self);
    final ChatLine line;
    try {
      line = ChatLine.fromJson(j);
    } on Object {
      // A row this build can't read stays a quiet gap in the thread, never
      // an error that stops the whole thread (a1c #2).
      return _deletedLine(row, self);
    }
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
      file: row.deleted || line.deleted ? null : line.file,
    );
  }

  static ChatFile? _file(Object? json) {
    if (json is! Map) return null;
    try {
      return ChatFile.fromJson(json.cast<String, Object?>());
    } on Object {
      return null;
    }
  }

  /// A deleted line is drawn from the row alone (id, time, who), never by
  /// parsing its JSON (a1c #2).
  ChatLineView _deletedLine(LineRow row, int? self) {
    final by = _json(row.byJson ?? '{}');
    final memberId = by['member_id'];
    final mine = self != null && memberId is num && memberId.toInt() == self;
    return ChatLineView(
      id: row.id,
      body: '',
      at: _micros(row.at),
      mine: mine,
      sender: mine ? '' : '${by['name'] ?? ''}',
      deleted: true,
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
    file: _file(_json(row.fileRef ?? '{}')['file']),
  );

  @override
  Stream<List<String>> watchTyping(String key) =>
      watchTypingAll().map((all) => all[key] ?? const <String>[]);

  /// Typing frames (core §3.9) by chat key: a group's room is its key; the
  /// admin chat's room is `a<my id>`. Each name drops when its frame
  /// expires.
  @override
  Stream<Map<String, List<String>>> watchTypingAll() {
    late StreamController<Map<String, List<String>>> out;
    final rooms = <String, Map<String, Timer>>{};
    void Function()? off;
    void emit() {
      if (out.isClosed) return;
      out.add({
        for (final e in rooms.entries)
          if (e.value.isNotEmpty) e.key: e.value.keys.toList(),
      });
    }

    out = StreamController<Map<String, List<String>>>(
      onListen: () async {
        final client = live;
        if (client == null) return emit();
        final adminRoom = 'a${await _self() ?? 0}';
        off = client.on((note) {
          if (note is! TypingNote) return;
          final key = note.room == adminRoom
              ? admin
              : (note.room.startsWith('g') ? note.room : null);
          if (key == null) return;
          final names = rooms.putIfAbsent(key, () => {});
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
        for (final names in rooms.values) {
          for (final t in names.values) {
            t.cancel();
          }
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
  Future<void> sendDriveFile(String key, ChatFile file, {String body = ''}) =>
      outbox.sendLine(
        key,
        body,
        fileRef: file.id,
        fileShown: {
          'id': file.id,
          'name': file.name,
          'size': file.size,
          'kind': file.kind,
          'mime': file.mime,
          'store': file.store,
          'drive': {'state': file.drive?.state ?? 'ready'},
          'duration_s': ?file.durationS,
          'mine': true,
          'available': true,
        },
      );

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
    // Online only (an edit is not queued): a failure is thrown so the
    // screen puts the text back and stays in edit mode (a1c #22).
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
      } else {
        return;
      }
    } on ApiError {
      // Read marks catch up with the next one.
      return;
    }
    await store.markConversationRead(key);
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
