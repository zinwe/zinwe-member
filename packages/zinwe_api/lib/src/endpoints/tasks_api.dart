import '../client/api_error.dart';
import '../client/zinwe_http.dart';
import '../models/parse.dart';
import '../models/task.dart';

/// The one task API, `/api/tasks/` (contracts/tasks.md §7; member-api T1–T5).
/// The member app calls it with its `Member` token, Zinwe Business with the
/// owner's `Token`; the server decides what each may do.
///
/// Member limits the server enforces (tasks §2, §6.6): `who.me` only on a new
/// task, no `who.group_id` (403 `assign_not_allowed`), no files from a phone
/// before Drive (403 `files_need_pc` on [attach] and on `attachmentIds`).
final class TasksApi {
  const TasksApi(this._http);

  final ZinweHttp _http;

  static const String _base = '/api/tasks/';

  static String _one(int id) => '$_base$id/';

  /// T1 `GET /api/tasks/`. With [changedSince] the page also holds removal
  /// tombstones and delete tombstones (`deleted: true`); keep
  /// [TaskPage.serverTime] for the next sync. [view] `day` loads the whole
  /// Day board (no cursor, [TaskPage.truncated] when a cap left tiles out).
  Future<TaskPage> list({
    String? scope,
    String? status,
    int? member,
    int? group,
    String? order,
    String? view,
    DateTime? changedSince,
    String? cursor,
    int? limit,
  }) async {
    final res = await _http.get(
      _base,
      query: {
        'scope': ?scope,
        'status': ?status,
        'member': ?member,
        'group': ?group,
        'order': ?order,
        'view': ?view,
        'changed_since': ?changedSince?.toUtc().toIso8601String(),
        'cursor': ?cursor,
        'limit': ?limit,
      },
    );
    return parseObject(res.data, readTaskPage);
  }

  /// T1 `GET /api/tasks/<id>/`; 404 when the caller can't see it.
  Future<Task> get(int id) async => Task.fromJson(await getJson(id));

  /// [get] as the server's JSON (the offline store keeps it as sent).
  Future<Map<String, Object?>> getJson(int id) async {
    final res = await _http.get(_one(id));
    final json = parseJsonObject(res.data);
    parseObject(json, Task.fromJson); // the shape must still be a Task
    return json;
  }

  /// T2 `POST /api/tasks/`, the one add-task sheet (tasks §6.5). A repeated
  /// [clientId] answers 200 with the same task (or its tombstone, L20).
  Future<Task> create({
    required String title,
    Map<String, Object?>? who,
    String? note,
    TaskDue? due,
    String? priority,
    List<Map<String, Object?>>? checklist,
    List<String>? attachmentIds,
    List<String>? attachmentRefs,
    String? mode,
    bool? inOrder,
    String? repeat,
    bool? postInGroup,
    TaskSource? source,
    String? createdVia,
    String? clientId,
  }) async {
    final json = await createJson({
      'title': title,
      'who': ?who,
      'note': ?note,
      'due': ?due?.toJson(),
      'priority': ?priority,
      'checklist': ?checklist,
      'attachment_ids': ?attachmentIds,
      'attachment_refs': ?attachmentRefs,
      'mode': ?mode,
      'in_order': ?inOrder,
      'repeat': ?repeat,
      'post_in_group': ?postInGroup,
      'source': ?source?.toJson(),
      'created_via': ?createdVia,
      'client_id': ?clientId,
    });
    return parseObject(json, Task.fromJson);
  }

  /// T2 with a ready body (the outbox replays the body it stored); answers
  /// the server's Task JSON.
  Future<Map<String, Object?>> createJson(Map<String, Object?> body) async {
    final res = await _http.post(_base, body: body);
    return _taskJson(res.data);
  }

  /// T3 `PATCH /api/tasks/<id>/`: only the keys in [changes] are sent
  /// (`title`, `note`, `due`, `priority`, `checklist`, `repeat`, `in_order`,
  /// `mode`). [ifRev] → 409 `conflict` when the task moved on.
  Future<Task> edit(int id, Map<String, Object?> changes, {int? ifRev}) async {
    final json = await editJson(id, {...changes, 'if_rev': ?ifRev});
    return parseObject(json, Task.fromJson);
  }

  /// T3 PATCH with a ready body (it may hold `if_rev`); the Task JSON.
  Future<Map<String, Object?>> editJson(
    int id,
    Map<String, Object?> body,
  ) async {
    final res = await _http.patch(_one(id), body: body);
    return _taskJson(res.data);
  }

  /// T3 `DELETE /api/tasks/<id>/`: a member's own personal task (204);
  /// assigned tasks answer 403 ("Cancel it instead.").
  Future<void> delete(int id) => _http.delete(_one(id));

  /// T3 `POST /api/tasks/<id>/action/`: `done`, `tick`, `undo` (with
  /// [undoOf]), … The answer carries the caller's `my_undo`. 409 codes:
  /// `undo_locked`, `undo_conflict`, `undo_not_yours`, `nothing_to_undo`.
  Future<Task> action(
    int id,
    String action, {
    String? note,
    int? stepId,
    bool? stepDone,
    int? memberId,
    int? fromMemberId,
    TaskDue? due,
    int? undoOf,
  }) async {
    final json = await actionJson(id, {
      'action': action,
      'note': ?note,
      'step_id': ?stepId,
      'step_done': ?stepDone,
      'member_id': ?memberId,
      'from_member_id': ?fromMemberId,
      'due': ?due?.toJson(),
      'undo_of': ?undoOf,
    });
    return parseObject(json, Task.fromJson);
  }

  /// T3 action with a ready body (`{"action": …}`); the Task JSON.
  Future<Map<String, Object?>> actionJson(
    int id,
    Map<String, Object?> body,
  ) async {
    final res = await _http.post('${_one(id)}action/', body: body);
    return _taskJson(res.data);
  }

  /// T3 `PUT /api/tasks/<id>/place/`: moves a Day board tile ([lane] `today`,
  /// `next` or `done`) after [afterId] (null = first). The due date never
  /// changes (L37).
  Future<TaskPlacement> place(int id, String lane, {int? afterId}) async {
    final res = await _http.put(
      '${_one(id)}place/',
      body: {'lane': lane, 'after_id': afterId},
    );
    return parseObject(res.data, TaskPlacement.fromJson);
  }

  /// T4 `POST /api/tasks/<id>/attachments/`: [fileId], a registration of
  /// the caller's that is `ready` in Drive (a phone), or [fileRef] (v18
  /// §3.8, a Drive file the caller may already open; a copy is attached).
  /// Without Drive a member session gets 403 `files_need_pc` (R4).
  Future<Task> attach(int id, {String? fileId, String? fileRef}) async =>
      parseObject(
        await attachJson(id, fileId: fileId, fileRef: fileRef),
        Task.fromJson,
      );

  /// T4 POST as the server's Task JSON (the offline store keeps it).
  Future<Map<String, Object?>> attachJson(
    int id, {
    String? fileId,
    String? fileRef,
  }) async {
    if ((fileId == null) == (fileRef == null)) {
      throw ArgumentError('Send fileId or fileRef, not both.');
    }
    final res = await _http.post(
      '${_one(id)}attachments/',
      body: {'file_id': ?fileId, 'file_ref': ?fileRef},
    );
    return _taskJson(res.data);
  }

  /// T4 `DELETE /api/tasks/<id>/attachments/<file_id>/`: members may remove
  /// files they added.
  Future<Task> detach(int id, String fileId) async =>
      parseObject(await detachJson(id, fileId), Task.fromJson);

  /// T4 DELETE as the server's Task JSON.
  Future<Map<String, Object?>> detachJson(int id, String fileId) async {
    final res = await _http.delete(
      '${_one(id)}attachments/${Uri.encodeComponent(fileId)}/',
    );
    return _taskJson(res.data);
  }

  /// T5 `GET /api/tasks/<id>/chat/`, oldest first, after line [after].
  Future<List<TaskChatLine>> chat(int id, {int? after}) async {
    final res = await _http.get('${_one(id)}chat/', query: {'after': ?after});
    return parseList(res.data, TaskChatLine.fromJson);
  }

  /// T5 `POST /api/tasks/<id>/chat/`; 403 on a `private` personal task.
  Future<TaskChatLine> say(int id, String body) async =>
      parseObject(await sayJson(id, {'body': body}), TaskChatLine.fromJson);

  /// T5 POST with a ready body; the `task_chat_line` JSON.
  Future<Map<String, Object?>> sayJson(
    int id,
    Map<String, Object?> body,
  ) async {
    final res = await _http.post('${_one(id)}chat/', body: body);
    final json = parseJsonObject(res.data);
    parseObject(json, TaskChatLine.fromJson);
    return json;
  }

  static Map<String, Object?> _taskJson(Object? data) {
    final json = parseJsonObject(data);
    parseObject(json, Task.fromJson); // the shape must still be a Task
    return json;
  }

  /// T5 `POST /api/tasks/<id>/chat/read/`.
  Future<void> markChatRead(int id) => _http.post('${_one(id)}chat/read/');
}

/// Reads a T1 answer: `results` holds tasks and removal tombstones
/// (`removed: true`, tasks C33) side by side.
TaskPage readTaskPage(Map<String, Object?> json) {
  final results = json['results'];
  final tasks = <Task>[];
  final taskJson = <Map<String, Object?>>[];
  final removed = <TaskRemoval>[];
  if (results is! List<Object?>) {
    throw const ResponseFormatError('No results list');
  }
  for (final item in results) {
    if (item is Map<String, Object?> && item['removed'] == true) {
      removed.add(parseObject(item, TaskRemoval.fromJson));
    } else {
      tasks.add(parseObject(item, Task.fromJson));
      taskJson.add(item! as Map<String, Object?>);
    }
  }
  final next = json['next_cursor'];
  final time = json['server_time'];
  return TaskPage(
    tasks: tasks,
    taskJson: taskJson,
    removed: removed,
    nextCursor: next is String && next.isNotEmpty ? next : null,
    serverTime: time is String ? DateTime.tryParse(time) : null,
    truncated: json['truncated'] == true,
  );
}
