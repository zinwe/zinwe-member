import 'package:zinwe_api/zinwe_api.dart';

/// The chat routes the sync engine and outbox need, as the server's JSON.
/// The member app reads member-api C1–C5 / A1–A2; Zinwe Business brings its
/// owner adapter with MB26 (owner group and admin chat routes).
///
/// Conversation keys (specs/v20.md §6.2): `g<id>` a group or direct chat,
/// `admin` the member's chat with the owner, `a<member id>` the owner's chat
/// with that member.
abstract interface class ChatSource {
  /// The key `admin_chat.*` events for [memberId] land under.
  String adminKey(int memberId);

  /// Every conversation key a full list load covers, with its JSON.
  Future<Map<String, Map<String, Object?>>> conversations();

  /// One conversation's JSON (a `fetch: true` upsert); null when gone.
  Future<Map<String, Object?>?> conversation(String key);

  /// Lines of [key], oldest first when [after] is given; else the newest
  /// page. Team chat Lines, or admin chat MessageJSON for admin keys.
  Future<List<Map<String, Object?>>> lines(
    String key, {
    int? after,
    int? before,
  });

  /// Lines of [key] newer than [after], oldest first, walking pages until
  /// a short page, at most [maxPages] (§6.3.5, a1c #4). `complete` is false
  /// when lines were left past the cap: the gap is too wide to fill and the
  /// caller loads the newest page fresh instead.
  Future<LinesAfter> linesAfter(String key, int after, {int maxPages});

  /// True when [key]'s lines are admin chat MessageJSON.
  bool isAdmin(String key);

  /// Posts a line with a ready body (`body`, `reply_to`, `client_ref`, …).
  Future<Map<String, Object?>> send(String key, Map<String, Object?> body);
}

/// What [ChatSource.linesAfter] brought: the lines (oldest first) and
/// whether every newer line came.
typedef LinesAfter = ({List<Map<String, Object?>> lines, bool complete});

/// How many pages a catch-up walks before it gives up on filling the gap.
const int catchUpPages = 4;

int? _lineId(Map<String, Object?> m) =>
    m['id'] is num ? (m['id']! as num).toInt() : null;

/// [ChatSource] for the member app (member-api C1–C5, A1–A2).
final class MemberChatSource implements ChatSource {
  const MemberChatSource(this._api);

  final MemberChatApi _api;

  static const String admin = 'admin';

  @override
  String adminKey(int memberId) => admin;

  @override
  bool isAdmin(String key) => key == admin;

  static int? _groupId(String key) =>
      key.startsWith('g') ? int.tryParse(key.substring(1)) : null;

  @override
  Future<Map<String, Map<String, Object?>>> conversations() async {
    final list = await _api.conversationsJson();
    return {
      for (final c in list)
        if (c['id'] is num) 'g${(c['id']! as num).toInt()}': c,
    };
  }

  @override
  Future<Map<String, Object?>?> conversation(String key) async {
    final id = _groupId(key);
    if (id == null) return null;
    try {
      return await _api.conversationJson(id);
    } on HttpStatusError catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  @override
  Future<List<Map<String, Object?>>> lines(
    String key, {
    int? after,
    int? before,
  }) async {
    if (isAdmin(key)) {
      // A1 is newest first, 50 per page, `before` only: [after] filters.
      final page = await _api.adminLinesJson(before: before);
      if (after == null) return page;
      return [
        for (final m in page)
          if (m['id'] is num && (m['id']! as num).toInt() > after) m,
      ];
    }
    final id = _groupId(key);
    if (id == null) return const [];
    return _api.linesJson(id, after: after, before: before);
  }

  /// C4 pages `after` 200 at a time, oldest first; A1 has `before` only
  /// (newest first, 50 a page), so it walks back from the newest page down
  /// to [after].
  @override
  Future<LinesAfter> linesAfter(
    String key,
    int after, {
    int maxPages = catchUpPages,
  }) async {
    final out = <int, Map<String, Object?>>{};
    if (isAdmin(key)) {
      int? before;
      for (var i = 0; i < maxPages; i++) {
        final page = await _api.adminLinesJson(before: before);
        var reached = page.length < adminPage;
        int? lowest;
        for (final m in page) {
          final id = _lineId(m);
          if (id == null) continue;
          if (id <= after) {
            reached = true;
          } else {
            out[id] = m;
          }
          if (lowest == null || id < lowest) lowest = id;
        }
        if (reached || lowest == null) {
          return (lines: _sorted(out), complete: true);
        }
        before = lowest;
      }
      return (lines: _sorted(out), complete: false);
    }
    final id = _groupId(key);
    if (id == null) {
      return (lines: const <Map<String, Object?>>[], complete: true);
    }
    var cursor = after;
    for (var i = 0; i < maxPages; i++) {
      final page = await _api.linesJson(id, after: cursor, limit: groupPage);
      var highest = cursor;
      for (final m in page) {
        final lineId = _lineId(m);
        if (lineId == null || lineId <= after) continue;
        out[lineId] = m;
        if (lineId > highest) highest = lineId;
      }
      if (page.length < groupPage || highest == cursor) {
        return (lines: _sorted(out), complete: true);
      }
      cursor = highest;
    }
    return (lines: _sorted(out), complete: false);
  }

  /// C4's largest page.
  static const int groupPage = 200;

  /// A1's page.
  static const int adminPage = 50;

  static List<Map<String, Object?>> _sorted(Map<int, Map<String, Object?>> m) =>
      [for (final k in m.keys.toList()..sort()) m[k]!];

  @override
  Future<Map<String, Object?>> send(
    String key,
    Map<String, Object?> body,
  ) async {
    if (isAdmin(key)) return _api.sendToOwnerJson(body);
    final id = _groupId(key);
    if (id == null) {
      throw const HttpStatusError(statusCode: 404, code: 'not_found');
    }
    return _api.sendJson(id, body);
  }
}

/// [ChatSource] with no chat: Zinwe Business until its owner adapter lands
/// (MB26). Lists are empty and sending is refused, so the outbox keeps the
/// line as "Tap to retry" instead of losing it.
final class NoChatSource implements ChatSource {
  const NoChatSource();

  @override
  String adminKey(int memberId) => 'a$memberId';

  @override
  bool isAdmin(String key) => key.startsWith('a');

  @override
  Future<Map<String, Map<String, Object?>>> conversations() async => const {};

  @override
  Future<Map<String, Object?>?> conversation(String key) async => null;

  @override
  Future<List<Map<String, Object?>>> lines(
    String key, {
    int? after,
    int? before,
  }) async => const [];

  @override
  Future<LinesAfter> linesAfter(
    String key,
    int after, {
    int maxPages = catchUpPages,
  }) async => (lines: const <Map<String, Object?>>[], complete: true);

  @override
  Future<Map<String, Object?>> send(String key, Map<String, Object?> body) =>
      Future.error(
        const HttpStatusError(
          statusCode: 404,
          code: 'not_found',
          detail: 'Chat is not in this app yet.',
        ),
      );
}
