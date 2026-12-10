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
  Future<Task> get(int id) async {
    final res = await _http.get(_one(id));
    return parseObject(res.data, Task.fromJson);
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
    String? mode,
    bool? inOrder,
    String? repeat,
    bool? postInGroup,
    TaskSource? source,
    String? createdVia,
    String? clientId,
  }) async {
    final res = await _http.post(
      _base,
      body: {
        'title': title,
        'who': ?who,
        'note': ?note,
        'due': ?due?.toJson(),
        'priority': ?priority,
        'checklist': ?checklist,
        'attachment_ids': ?attachmentIds,
        'mode': ?mode,
        'in_order': ?inOrder,
        'repeat': ?repeat,
        'post_in_group': ?postInGroup,
        'source': ?source?.toJson(),
        'created_via': ?createdVia,
        'client_id': ?clientId,
      },
    );
    return parseObject(res.data, Task.fromJson);
  }

  /// T3 `PATCH /api/tasks/<id>/`: only the keys in [changes] are sent
  /// (`title`, `note`, `due`, `priority`, `checklist`, `repeat`, `in_order`,
  /// `mode`). [ifRev] → 409 `conflict` when the task moved on.
  Future<Task> edit(int id, Map<String, Object?> changes, {int? ifRev}) async {
    final res = await _http.patch(
      _one(id),
      body: {...changes, 'if_rev': ?ifRev},
    );
    return parseObject(res.data, Task.fromJson);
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
    final res = await _http.post(
      '${_one(id)}action/',
      body: {
        'action': action,
        'note': ?note,
        'step_id': ?stepId,
        'step_done': ?stepDone,
        'member_id': ?memberId,
        'from_member_id': ?fromMemberId,
        'due': ?due?.toJson(),
        'undo_of': ?undoOf,
      },
    );
    return parseObject(res.data, Task.fromJson);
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

  /// T4 `POST /api/tasks/<id>/attachments/`. A member session gets 403
  /// `files_need_pc` until Drive (R4).
  Future<Task> attach(int id, String fileId) async {
    final res = await _http.post(
      '${_one(id)}attachments/',
      body: {'file_id': fileId},
    );
    return parseObject(res.data, Task.fromJson);
  }

  /// T4 `DELETE /api/tasks/<id>/attachments/<file_id>/`: members may remove
  /// files they added.
  Future<Task> detach(int id, String fileId) async {
    final res = await _http.delete(
      '${_one(id)}attachments/${Uri.encodeComponent(fileId)}/',
    );
    return parseObject(res.data, Task.fromJson);
  }

  /// T5 `GET /api/tasks/<id>/chat/`, oldest first, after line [after].
  Future<List<TaskChatLine>> chat(int id, {int? after}) async {
    final res = await _http.get('${_one(id)}chat/', query: {'after': ?after});
    return parseList(res.data, TaskChatLine.fromJson);
  }

  /// T5 `POST /api/tasks/<id>/chat/`; 403 on a `private` personal task.
  Future<TaskChatLine> say(int id, String body) async {
    final res = await _http.post('${_one(id)}chat/', body: {'body': body});
    return parseObject(res.data, TaskChatLine.fromJson);
  }

  /// T5 `POST /api/tasks/<id>/chat/read/`.
  Future<void> markChatRead(int id) => _http.post('${_one(id)}chat/read/');
}

/// Reads a T1 answer: `results` holds tasks and removal tombstones
/// (`removed: true`, tasks C33) side by side.
TaskPage readTaskPage(Map<String, Object?> json) {
  final results = json['results'];
  final tasks = <Task>[];
  final removed = <TaskRemoval>[];
  if (results is! List<Object?>) {
    throw const ResponseFormatError('No results list');
  }
  for (final item in results) {
    if (item is Map<String, Object?> && item['removed'] == true) {
      removed.add(parseObject(item, TaskRemoval.fromJson));
    } else {
      tasks.add(parseObject(item, Task.fromJson));
    }
  }
  final next = json['next_cursor'];
  final time = json['server_time'];
  return TaskPage(
    tasks: tasks,
    removed: removed,
    nextCursor: next is String && next.isNotEmpty ? next : null,
    serverTime: time is String ? DateTime.tryParse(time) : null,
    truncated: json['truncated'] == true,
  );
}
