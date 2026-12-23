import '../client/zinwe_http.dart';
import '../models/chat.dart';
import '../models/chat_file.dart';
import '../models/parse.dart';

/// Team chat, admin chat and files for a signed-in member (member-api §3
/// C1–C11, A1–A3, F1, F3–F7). Every route takes the `Member` token.
///
/// [clientRef] on a send is the uuid of the optimistic bubble; the answer and
/// the live event echo it (core §3.7).
final class MemberChatApi {
  const MemberChatApi(this._http);

  final ZinweHttp _http;

  static const String _chat = '/api/member/chat/';
  static const String _admin = '/api/member/admin-chat/';
  static const String _files = '/api/member/chat/files/';

  // --- C1–C11 team chat ------------------------------------------------------

  /// C1: the member's groups and direct chats.
  Future<List<Conversation>> conversations() async =>
      parseList(await conversationsJson(), Conversation.fromJson);

  /// C1 as the server's JSON (the offline store keeps it as sent).
  Future<List<Map<String, Object?>>> conversationsJson() async {
    final res = await _http.get(_chat);
    return _checked(res.data, Conversation.fromJson);
  }

  /// C2: one chat; 404 when it isn't theirs.
  Future<Conversation> conversation(int id) async =>
      parseObject(await conversationJson(id), Conversation.fromJson);

  /// C2 as the server's JSON.
  Future<Map<String, Object?>> conversationJson(int id) async {
    final res = await _http.get('$_chat$id/');
    return _checkedOne(res.data, Conversation.fromJson);
  }

  /// C3: pin, mute or mark unread (only the keys given are sent).
  Future<Conversation> setFlags(
    int id, {
    bool? pinned,
    bool? muted,
    bool? unread,
  }) async => parseObject(
    await setFlagsJson(id, pinned: pinned, muted: muted, unread: unread),
    Conversation.fromJson,
  );

  /// C3 as the server's JSON (the store keeps the chat as answered).
  Future<Map<String, Object?>> setFlagsJson(
    int id, {
    bool? pinned,
    bool? muted,
    bool? unread,
  }) async {
    final res = await _http.patch(
      '$_chat$id/',
      body: {'pinned': ?pinned, 'muted': ?muted, 'unread': ?unread},
    );
    return _checkedOne(res.data, Conversation.fromJson);
  }

  /// C4: a page of lines (50 by default, at most 200).
  Future<List<ChatLine>> lines(
    int id, {
    int? after,
    int? before,
    int? limit,
  }) async => parseList(
    await linesJson(id, after: after, before: before, limit: limit),
    ChatLine.fromJson,
  );

  /// C4 as the server's JSON.
  Future<List<Map<String, Object?>>> linesJson(
    int id, {
    int? after,
    int? before,
    int? limit,
  }) async {
    final res = await _http.get(
      '$_chat$id/messages/',
      query: {'after': ?after, 'before': ?before, 'limit': ?limit},
    );
    return _checked(res.data, ChatLine.fromJson);
  }

  /// C5: sends a line. [fileId] must be the member's own registration;
  /// [fileRef] (v18 §3.8) reuses a ready Drive file the member may open (the
  /// server attaches a copy). Never both.
  Future<ChatLine> send(
    int id, {
    required String body,
    int? replyTo,
    String? fileId,
    String? fileRef,
    String? clientRef,
  }) async => parseObject(
    await sendJson(id, {
      'body': body,
      'reply_to': ?replyTo,
      'file_id': ?fileId,
      'file_ref': ?fileRef,
      'client_ref': ?clientRef,
    }),
    ChatLine.fromJson,
  );

  /// C5 with a ready body (the outbox replays the body it stored); the Line
  /// JSON.
  Future<Map<String, Object?>> sendJson(
    int id,
    Map<String, Object?> body,
  ) async {
    final res = await _http.post('$_chat$id/messages/', body: body);
    return _checkedOne(res.data, ChatLine.fromJson);
  }

  /// C6: edits an own line (within 15 minutes).
  Future<ChatLine> edit(int id, int lineId, String body) async =>
      parseObject(await editJson(id, lineId, body), ChatLine.fromJson);

  /// C6 as the server's Line JSON.
  Future<Map<String, Object?>> editJson(int id, int lineId, String body) async {
    final res = await _http.patch(
      '$_chat$id/messages/$lineId/',
      body: {'body': body},
    );
    return _checkedOne(res.data, ChatLine.fromJson);
  }

  /// C7: deletes an own line for everyone.
  Future<ChatLine> deleteLine(int id, int lineId) async =>
      parseObject(await deleteLineJson(id, lineId), ChatLine.fromJson);

  /// C7 as the server's Line JSON (`deleted: true`).
  Future<Map<String, Object?>> deleteLineJson(int id, int lineId) async {
    final res = await _http.delete('$_chat$id/messages/$lineId/');
    return _checkedOne(res.data, ChatLine.fromJson);
  }

  /// C8: marks the chat read.
  Future<void> markRead(int id) => _http.post('$_chat$id/read/');

  /// C9: opens (or finds) the direct chat with a teammate.
  Future<Conversation> startDirect(int memberId) async {
    final res = await _http.post(
      '${_chat}direct/',
      body: {'member_id': memberId},
    );
    return parseObject(res.data, Conversation.fromJson);
  }

  /// C10: teammates this member shares a group with.
  Future<List<TeamPerson>> people() async {
    final res = await _http.get('${_chat}people/');
    return parseList(res.data, TeamPerson.fromJson);
  }

  /// C11: reports a chat or one line to the owner. Returns the report id.
  Future<int> report(int id, {int? messageId, String? note}) async {
    final res = await _http.post(
      '$_chat$id/report/',
      body: {'message_id': ?messageId, 'note': ?note},
    );
    return parseObject(res.data, readId);
  }

  // --- A1–A3 admin chat (this member ↔ the owner) ----------------------------

  /// A1: newest first, 50 per page; [before] pages back.
  Future<List<AdminMessage>> adminLines({int? before}) async =>
      parseList(await adminLinesJson(before: before), AdminMessage.fromJson);

  /// A1 as the server's JSON.
  Future<List<Map<String, Object?>>> adminLinesJson({int? before}) async {
    final res = await _http.get(_admin, query: {'before': ?before});
    return _checked(res.data, AdminMessage.fromJson);
  }

  /// A2: a reply to the owner; [aboutTask] makes it a task thread line.
  Future<AdminMessage> sendToOwner({
    required String body,
    String? fileId,
    String? fileRef,
    int? aboutTask,
    String? clientRef,
  }) async => parseObject(
    await sendToOwnerJson({
      'body': body,
      'file_id': ?fileId,
      'file_ref': ?fileRef,
      'about_task': ?aboutTask,
      'client_ref': ?clientRef,
    }),
    AdminMessage.fromJson,
  );

  /// A2 with a ready body; the MessageJSON.
  Future<Map<String, Object?>> sendToOwnerJson(
    Map<String, Object?> body,
  ) async {
    final res = await _http.post(_admin, body: body);
    return _checkedOne(res.data, AdminMessage.fromJson);
  }

  /// A3: marks the owner's lines read. Returns how many changed.
  Future<int> markAdminRead() async {
    final res = await _http.post('${_admin}read/');
    return parseObject(res.data, (json) => readInt(json, 'marked'));
  }

  // --- F1–F9 files -------------------------------------------------------------

  /// F1: may this member send files, how big, and the company's Drive rules.
  Future<FilesInfo> filesInfo() async {
    final res = await _http.get(_files);
    return parseObject(res.data, FilesInfo.fromJson);
  }

  /// F2 (v18 §3.6): registers a file this phone will send to the company's
  /// Drive. A phone keeps no file, so it sends no `local_ref`; the answer's
  /// [RegisteredFile.upload] is the session for the bytes. 403
  /// `files_need_pc` (with `reason`) when the file can't go to Drive; 400
  /// `store_choice_required` never happens for a phone (`ask` → Drive).
  Future<RegisteredFile> registerFile({
    required String name,
    required int size,
    required FileTarget target,
    String mime = '',
    String? thumbB64,
    int? width,
    int? height,
    num? durationS,
    bool voiceNote = false,
  }) async {
    final res = await _http.post(
      _files,
      body: {
        'name': name,
        'size': size,
        'mime': mime,
        'target': target.toJson(),
        'thumb_b64': ?thumbB64,
        'width': ?width,
        'height': ?height,
        'duration_s': ?durationS,
        if (voiceNote) 'voice_note': true,
      },
    );
    return parseObject(res.data, readRegisteredFile);
  }

  /// F8 `drive/session/`: a new upload session for a file this member
  /// registered (an hour each, at most 5 per file: 409 `too_many_tries`).
  Future<FileUpload> driveSession(String fileId) async {
    final res = await _http.post('${_one(fileId)}drive/session/');
    return parseObject(res.data, FileUpload.fromJson);
  }

  /// F8 `drive/done/`: the bytes are in Drive; the server checks the file
  /// and answers it `ready`. 400 `drive_file_mismatch` when it doesn't match.
  Future<ChatFile> driveDone(String fileId, String driveFileId) async {
    final res = await _http.post(
      '${_one(fileId)}drive/done/',
      body: {'drive_file_id': driveFileId},
    );
    return parseObject(res.data, ChatFile.fromJson);
  }

  /// F8 `drive/failed/`: [reason] `network`, `quota`, `cancelled`, `other`.
  Future<ChatFile> driveFailed(String fileId, String reason) async {
    final res = await _http.post(
      '${_one(fileId)}drive/failed/',
      body: {'reason': reason},
    );
    return parseObject(res.data, ChatFile.fromJson);
  }

  /// F9 (v18 §3.8): ready Drive files this member may open, one row per
  /// Drive file; an empty [q] lists the newest. [limit] at most 50.
  Future<List<FileSearchHit>> searchFiles({
    String q = '',
    String? kind,
    int? limit,
  }) async {
    final res = await _http.get(
      '${_files}search/',
      query: {'q': q, 'kind': ?kind, 'limit': ?limit},
    );
    final data = res.data;
    final results = data is Map<String, Object?> ? data['results'] : null;
    return parseList(results ?? const <Object?>[], FileSearchHit.fromJson);
  }

  /// C43 link preview: 200 = a card. Any refusal throws ([HttpStatusError]
  /// 400/404/410/422 = no card, cacheable; 429/5xx = ask later).
  Future<LinkPreview> linkPreview(String url) async {
    final res = await _http.get('/api/chat/preview/', query: {'url': url});
    return parseObject(res.data, LinkPreview.fromJson);
  }

  String _one(String fileId) => '$_files${Uri.encodeComponent(fileId)}/';

  /// F3: one file the member may see.
  Future<ChatFile> file(String fileId) async {
    final res = await _http.get('$_files${Uri.encodeComponent(fileId)}/');
    return parseObject(res.data, ChatFile.fromJson);
  }

  /// F4: a relay link; 410 when the sender stopped sharing it.
  Future<FileTicket> fileTicket(String fileId) async {
    final res = await _http.post(
      '$_files${Uri.encodeComponent(fileId)}/ticket/',
    );
    return parseObject(res.data, FileTicket.fromJson);
  }

  /// F5: the thumbnail path (root-relative), to load with the image cache.
  String thumbPath(String fileId) =>
      '$_files${Uri.encodeComponent(fileId)}/thumb/';

  /// F5: the thumbnail bytes (an image); 404 when the file has none.
  Future<List<int>> thumb(String fileId) => _http.getBytes(thumbPath(fileId));

  /// F6: stops sharing a file this member sent (from any of their devices).
  Future<ChatFile> stopFile(String fileId) async {
    final res = await _http.post('$_files${Uri.encodeComponent(fileId)}/stop/');
    return parseObject(res.data, ChatFile.fromJson);
  }

  /// F7: files this member still shares, newest first.
  Future<List<ChatFile>> sharedFiles() async {
    final res = await _http.get('${_files}shared/');
    return parseList(res.data, ChatFile.fromJson);
  }

  /// Reads an F2 answer: FileJSON plus an optional `upload`.
  static RegisteredFile readRegisteredFile(Map<String, Object?> json) {
    final upload = json['upload'];
    return RegisteredFile(
      file: ChatFile.fromJson(json),
      upload: upload is Map<String, Object?>
          ? FileUpload.fromJson(upload)
          : null,
    );
  }

  /// The JSON list as sent, after checking every item parses.
  static List<Map<String, Object?>> _checked<T>(
    Object? data,
    T Function(Map<String, Object?> json) fromJson,
  ) {
    final list = parseJsonList(data);
    parseList(list, fromJson);
    return list;
  }

  static Map<String, Object?> _checkedOne<T>(
    Object? data,
    T Function(Map<String, Object?> json) fromJson,
  ) {
    final json = parseJsonObject(data);
    parseObject(json, fromJson);
    return json;
  }
}
