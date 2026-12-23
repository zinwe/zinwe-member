// ignore_for_file: close_sinks
import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_core/zinwe_core.dart' show UploadJob;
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
       typingAll = StreamController<Map<String, List<String>>>.broadcast(),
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

  /// Lines [loadOlder] says it added; with [olderError] it throws.
  int olderCount = 0;
  Exception? olderError;

  /// What [serverNow] says.
  DateTime now = DateTime.utc(2026, 12, 22, 10);

  /// When set, [send] / [edit] / [setPinned] throw it.
  Exception? sendError;
  Exception? editError;
  Exception? pinError;

  @override
  Future<int> loadOlder(String key) async {
    life.add('older $key');
    final e = olderError;
    if (e != null) throw e;
    return olderCount;
  }

  @override
  Future<DateTime> serverNow() async => now;

  /// Typing per conversation key, for the list.
  final StreamController<Map<String, List<String>>> typingAll;

  @override
  Stream<Map<String, List<String>>> watchTypingAll() => typingAll.stream;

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
  Future<void> send(String key, String body, {int? replyTo}) async {
    calls.add('send $key "$body" reply:$replyTo');
    final e = sendError;
    if (e != null) throw e;
  }

  @override
  Future<void> sendDriveFile(
    String key,
    ChatFile file, {
    String body = '',
    int? replyTo,
  }) async {
    calls.add(
      'drive $key ${file.id} "$body"${replyTo == null ? '' : ' reply:$replyTo'}',
    );
    final e = sendError;
    if (e != null) throw e;
  }

  @override
  Future<void> retry(String clientRef) async => calls.add('retry $clientRef');

  @override
  Future<void> edit(String key, int lineId, String body) async {
    calls.add('edit $key $lineId "$body"');
    final e = editError;
    if (e != null) throw e;
  }

  @override
  Future<void> delete(String key, int lineId) async =>
      calls.add('delete $key $lineId');

  @override
  Future<void> markRead(String key) async => calls.add('read $key');

  @override
  Future<void> setMuted(String key, {required bool muted}) async =>
      calls.add('mute $key $muted');

  @override
  Future<void> setPinned(String key, {required bool pinned}) async {
    calls.add('pin $key $pinned');
    final e = pinError;
    if (e != null) throw e;
  }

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

  /// The held list at once, then every [push] (no gap between the two).
  @override
  Stream<List<Task>> watchTasks() {
    late final StreamController<List<Task>> out;
    StreamSubscription<List<Task>>? sub;
    out = StreamController<List<Task>>(
      onListen: () {
        sub = _updates.stream.listen(out.add);
        out.add(tasks);
      },
      // Not returned: a broadcast cancel's future belongs to the root zone,
      // which a widget test's fake clock never runs.
      onCancel: () {
        unawaited(sub?.cancel());
        unawaited(out.close());
      },
    );
    return out.stream;
  }

  @override
  Stream<Set<int>> watchPending() => Stream.value(const {});

  @override
  Future<int?> selfId() async => self;

  @override
  DateTime serverNow() => now;

  /// Op ids still queued (an Undo takes them back).
  final Set<String> queued = {};

  /// False: every Done already left the phone.
  bool keepQueued = true;

  @override
  Future<String> markDone(Task task) async {
    calls.add('done ${task.id}');
    final op = 'op-${calls.length}';
    if (keepQueued) queued.add(op);
    return op;
  }

  @override
  Future<bool> cancelQueued(String opId) async {
    calls.add('cancel $opId');
    return queued.remove(opId);
  }

  @override
  Future<void> act(Task task, String action, {String note = ''}) async => calls
      .add(note.isEmpty ? '$action ${task.id}' : '$action ${task.id} $note');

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

  @override
  Future<void> attachDriveFile(Task task, String fileRef) async =>
      calls.add('attach ${task.id} $fileRef');

  @override
  Future<void> detach(Task task, String fileId) async =>
      calls.add('detach ${task.id} $fileId');

  /// What [dayBoard] answers; [tasks] when null.
  List<Task>? board;

  @override
  Future<List<Task>> dayBoard() async {
    calls.add('day');
    return board ?? tasks;
  }

  @override
  Future<void> place(Task task, String lane, {int? afterId}) async =>
      calls.add('place ${task.id} $lane after:$afterId');
}

/// Files for the screens: uploads, Drive search, fetch and open, previews.
final class FakeFilesRepo implements FilesRepo {
  FakeFilesRepo({this.hits = const [], this.online});

  List<FileSearchHit> hits;
  bool? online;
  final List<String> calls = [];
  final StreamController<List<UploadJob>> jobs =
      StreamController<List<UploadJob>>.broadcast();
  List<UploadJob> held = const [];

  /// When set, [upload] / [fetch] throw it.
  FileRefusal? refuseUpload;
  FileRefusal? refuseFetch;
  final Map<String, LinkPreview> previews = {};

  @override
  Future<FilesInfo> info() async => const FilesInfo(allowed: true);

  @override
  void forgetInfo() => calls.add('forget info');

  @override
  Stream<List<UploadJob>> watchUploads() async* {
    yield held;
    yield* jobs.stream;
  }

  @override
  Future<void> upload(
    PickedFile file, {
    required FileTarget target,
    String? convKey,
    String body = '',
    bool privateTask = false,
  }) async {
    calls.add(
      'upload ${file.name} ${jsonEncode(target.toJson())} $convKey'
      '${privateTask ? ' private' : ''}',
    );
    final e = refuseUpload;
    if (e != null) throw e;
  }

  @override
  Future<void> retryUpload(String jobId) async => calls.add('retry $jobId');

  @override
  Future<void> cancelUpload(String jobId) async => calls.add('cancel $jobId');

  @override
  Future<List<FileSearchHit>> search(String q, {String? kind}) async {
    calls.add('search "$q"');
    return [
      for (final h in hits)
        if (h.file.name.toLowerCase().contains(q.toLowerCase().trim())) h,
    ];
  }

  @override
  Future<String> fetch(
    ChatFile file, {
    void Function(double)? onProgress,
  }) async {
    calls.add('fetch ${file.id}');
    final e = refuseFetch;
    if (e != null) throw e;
    return '/cache/opened/${file.id}-${file.name}';
  }

  @override
  Future<void> openLocal(String path, {String mime = ''}) async =>
      calls.add('open $path');

  @override
  Future<bool?> holderOnline(ChatFile file) async {
    calls.add('online ${file.id}');
    return online;
  }

  @override
  Future<LinkPreview?> preview(String url) async => previews[url];
}

final class FakePicking implements FilePicking {
  List<PickedFile> next = const [
    PickedFile(path: '/tmp/site.jpg', name: 'site.jpg', size: 2400000),
  ];
  final List<String> calls = [];

  @override
  Future<List<PickedFile>> camera() async {
    calls.add('camera');
    return next;
  }

  @override
  Future<List<PickedFile>> gallery() async {
    calls.add('gallery');
    return next;
  }

  @override
  Future<List<PickedFile>> files() async {
    calls.add('files');
    return next;
  }

  @override
  Future<void> clearCache() async => calls.add('clear');
}

/// A voice player that records what it was asked.
final class FakeVoice implements VoiceAudio {
  final List<String> calls = [];
  final StreamController<Duration> pos = StreamController.broadcast();
  final StreamController<bool> on = StreamController.broadcast();
  final StreamController<void> end = StreamController.broadcast();
  bool failLoad = false;

  @override
  Future<Duration?> load(String path) async {
    calls.add('load $path');
    if (failLoad) throw StateError('codec');
    return const Duration(seconds: 31);
  }

  @override
  Future<void> play() async {
    calls.add('play');
    on.add(true);
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
    on.add(false);
  }

  @override
  Future<void> seek(Duration to) async => calls.add('seek $to');

  @override
  Future<void> setSpeed(double speed) async => calls.add('speed $speed');

  @override
  Stream<Duration> get position => pos.stream;

  @override
  Stream<bool> get playing => on.stream;

  @override
  Stream<void> get completed => end.stream;

  @override
  Future<void> dispose() async => calls.add('dispose');
}

ChatFile chatFile(
  String id, {
  String name = 'lumen-hero-v3.png',
  int size = 2400000,
  String kind = 'image',
  String store = 'drive',
  String drive = 'ready',
  bool available = true,
  bool mine = false,
  num? durationS,
  String sender = 'Asha Rao',
}) => ChatFile.fromJson({
  'id': id,
  'name': name,
  'size': size,
  'kind': kind,
  'mime': '',
  'store': store,
  'drive': {'state': drive},
  'state': 'ready',
  'available': available,
  'mine': mine,
  'duration_s': ?durationS,
  'sender': {'kind': 'member', 'name': sender},
});

/// Overrides for the file pieces.
List<Override> fileOverrides(
  FakeFilesRepo files, {
  FakePicking? picking,
  FakeVoice? voice,
  FilesSend send = FilesSend.drive,
  String company = 'Kitecrest',
}) => [
  filesRepoProvider.overrideWithValue(files),
  filesSendProvider.overrideWithValue(send),
  companyNameProvider.overrideWithValue(company),
  filePickingProvider.overrideWithValue(picking ?? FakePicking()),
  if (voice != null) voiceAudioProvider.overrideWithValue(() => voice),
];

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
  String? visibility,
  List<Map<String, Object?>> people = const [],
  bool inOrder = false,
  Map<String, Object?>? me,
  Map<String, Object?>? board,
  List<Map<String, Object?>> attachments = const [],
}) => Task.fromJson({
  'id': id,
  'rev': 1,
  'kind': kind,
  'visibility': ?visibility,
  'people': people,
  'title': title,
  'status': status,
  'priority': priority,
  'created_at': created,
  'status_changed_at': ?statusChangedAt,
  'my_undo': ?undo,
  'steps': steps,
  'due': ?due,
  'in_order': inOrder,
  'me': ?me,
  'board': ?board,
  'attachments': attachments,
});

/// [files] (and the rest of [fileOverrides]) are always there: the chat
/// and task screens read the file pieces.
Widget host(
  Widget child,
  List<Override> overrides, {
  FakeFilesRepo? files,
  FakePicking? picking,
  FakeVoice? voice,
  FilesSend send = FilesSend.drive,
}) => ProviderScope(
  overrides: [
    ...overrides,
    ...fileOverrides(
      files ?? FakeFilesRepo(),
      picking: picking,
      voice: voice,
      send: send,
    ),
  ],
  child: MaterialApp(theme: ZinweTheme.light(), home: child),
);
