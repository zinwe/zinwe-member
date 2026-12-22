import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_features/zinwe_features.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

final class FakeChatRepo implements ChatRepo {
  FakeChatRepo({
    List<ChatSummary>? chats,
    List<ChatLineView>? lines,
    this.can = const ChatAbilities(reply: true, edit: true, delete: true),
  }) : chats = StreamController<List<ChatSummary>>.broadcast(),
       thread = StreamController<List<ChatLineView>>.broadcast(),
       typers = StreamController<List<String>>.broadcast(),
       _chats = chats ?? const [],
       _lines = lines ?? const [];

  final StreamController<List<ChatSummary>> chats;
  final StreamController<List<ChatLineView>> thread;
  final StreamController<List<String>> typers;
  final List<ChatSummary> _chats;
  final List<ChatLineView> _lines;
  final List<String> calls = [];

  /// opened / closed / older, apart from [calls].
  final List<String> life = [];
  ChatAbilities can;

  @override
  ChatAbilities abilities(String key) => can;

  @override
  Future<void> opened(String key) async => life.add('opened $key');

  @override
  void closed(String key) => life.add('closed $key');

  @override
  Future<int> loadOlder(String key) async {
    life.add('older $key');
    return 0;
  }

  @override
  Stream<List<ChatSummary>> watchChats() async* {
    yield _chats;
    yield* chats.stream;
  }

  @override
  Stream<List<ChatLineView>> watchThread(String key) async* {
    yield _lines;
    yield* thread.stream;
  }

  @override
  Stream<List<String>> watchTyping(String key) => typers.stream;

  @override
  Future<void> send(String key, String body, {int? replyTo}) async =>
      calls.add('send $key "$body" reply:$replyTo');

  @override
  Future<void> retry(String clientRef) async => calls.add('retry $clientRef');

  @override
  Future<void> edit(String key, int lineId, String body) async =>
      calls.add('edit $key $lineId "$body"');

  @override
  Future<void> delete(String key, int lineId) async =>
      calls.add('delete $key $lineId');

  @override
  Future<void> markRead(String key) async => calls.add('read $key');

  @override
  Future<void> setMuted(String key, {required bool muted}) async =>
      calls.add('mute $key $muted');

  @override
  Future<void> setPinned(String key, {required bool pinned}) async =>
      calls.add('pin $key $pinned');

  @override
  void typing(String key, {required bool on}) =>
      calls.add('typing $key ${on ? 'on' : 'off'}');

  @override
  Future<String> draft(String key) async => '';

  @override
  Future<void> saveDraft(String key, String text) async {}
}

final class FakeTasksRepo implements TasksRepo {
  FakeTasksRepo(this.tasks, {DateTime? now, this.self = 4})
    : now = now ?? DateTime.utc(2026, 12, 22, 10);

  List<Task> tasks;
  DateTime now;
  final int? self;
  final List<String> calls = [];
  final List<NewTask> created = [];
  UndoOutcome undoAnswer = UndoOutcome.undone;
  final StreamController<List<Task>> _updates = StreamController.broadcast();

  void push(List<Task> next) {
    tasks = next;
    _updates.add(next);
  }

  @override
  Stream<List<Task>> watchTasks() async* {
    yield tasks;
    yield* _updates.stream;
  }

  @override
  Stream<Set<int>> watchPending() => Stream.value(const {});

  @override
  Future<int?> selfId() async => self;

  @override
  DateTime serverNow() => now;

  @override
  Future<void> markDone(Task task) async => calls.add('done ${task.id}');

  @override
  Future<void> tick(Task task, TaskStep step, {required bool done}) async =>
      calls.add('tick ${task.id} ${step.id} $done');

  @override
  Future<UndoOutcome> undo(Task task) async {
    calls.add('undo ${task.id} ${task.myUndo?.activityId}');
    return undoAnswer;
  }

  @override
  Future<void> create(NewTask task) async => created.add(task);
}

Task task(
  int id, {
  String title = 'A task',
  String status = 'todo',
  String created = '2026-12-20T09:00:00Z',
  String? statusChangedAt,
  Map<String, Object?>? undo,
  List<Map<String, Object?>> steps = const [],
  Map<String, Object?>? due,
  String priority = 'normal',
  String kind = 'personal',
}) => Task.fromJson({
  'id': id,
  'rev': 1,
  'kind': kind,
  'title': title,
  'status': status,
  'priority': priority,
  'created_at': created,
  'status_changed_at': ?statusChangedAt,
  'my_undo': ?undo,
  'steps': steps,
  'due': ?due,
});

Widget host(Widget child, List<Override> overrides) => ProviderScope(
  overrides: overrides,
  child: MaterialApp(theme: ZinweTheme.light(), home: child),
);
