import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:zinwe_api/zinwe_api.dart';

import '../storage/key_value_store.dart';

/// The server routes an upload needs (member-api F2 / F8). The member app
/// reads [MemberDriveRoutes]; Zinwe Business brings its own with MB26.
abstract interface class DriveRoutes {
  Future<RegisteredFile> register({
    required String name,
    required int size,
    required FileTarget target,
    String mime,
    num? durationS,
    bool voiceNote,
  });

  Future<FileUpload> session(String fileId);

  Future<ChatFile> done(String fileId, String driveFileId);

  Future<void> failed(String fileId, String reason);
}

/// [DriveRoutes] over member-api F2 / F8.
final class MemberDriveRoutes implements DriveRoutes {
  const MemberDriveRoutes(this.api);

  final MemberChatApi api;

  @override
  Future<RegisteredFile> register({
    required String name,
    required int size,
    required FileTarget target,
    String mime = '',
    num? durationS,
    bool voiceNote = false,
  }) => api.registerFile(
    name: name,
    size: size,
    target: target,
    mime: mime,
    durationS: durationS,
    voiceNote: voiceNote,
  );

  @override
  Future<FileUpload> session(String fileId) => api.driveSession(fileId);

  @override
  Future<ChatFile> done(String fileId, String driveFileId) =>
      api.driveDone(fileId, driveFileId);

  @override
  Future<void> failed(String fileId, String reason) =>
      api.driveFailed(fileId, reason);
}

/// Where an upload is.
enum UploadPhase {
  /// Waiting for its turn, the network, or a new session.
  waiting,

  /// Bytes are going to Google.
  uploading,

  /// In Drive; the chat line or task attach is being sent.
  sending,

  /// Stopped for good: [UploadJob.problem] says why.
  failed,
}

/// One file on its way to the company's Drive (v18 §3.6). Kept in the
/// phone's secure storage until it is delivered, so an app kill or a lost
/// connection resumes it from where Google stands.
@immutable
final class UploadJob {
  const UploadJob({
    required this.id,
    required this.path,
    required this.name,
    required this.size,
    required this.target,
    required this.createdAt,
    this.mime = '',
    this.convKey,
    this.body = '',
    this.durationS,
    this.voiceNote = false,
    this.fileId,
    this.sessionUrl,
    this.sessionEnds,
    this.chunkBytes = 8 * 1024 * 1024,
    this.sessions = 0,
    this.sent = 0,
    this.phase = UploadPhase.waiting,
    this.problem,
    this.file,
  });

  factory UploadJob.fromJson(Map<String, Object?> j) => UploadJob(
    id: '${j['id']}',
    path: '${j['path']}',
    name: '${j['name']}',
    size: (j['size']! as num).toInt(),
    target: FileTarget.fromJson(j['target'])!,
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      (j['created_at']! as num).toInt(),
      isUtc: true,
    ),
    mime: '${j['mime'] ?? ''}',
    convKey: j['conv'] as String?,
    body: '${j['body'] ?? ''}',
    durationS: j['duration_s'] as num?,
    voiceNote: j['voice_note'] == true,
    fileId: j['file_id'] as String?,
    sessionUrl: j['session_url'] as String?,
    sessionEnds: j['session_ends'] is num
        ? DateTime.fromMillisecondsSinceEpoch(
            (j['session_ends']! as num).toInt(),
            isUtc: true,
          )
        : null,
    chunkBytes: (j['chunk_bytes'] as num?)?.toInt() ?? 8 * 1024 * 1024,
    sessions: (j['sessions'] as num?)?.toInt() ?? 0,
    sent: (j['sent'] as num?)?.toInt() ?? 0,
    phase: UploadPhase.values.firstWhere(
      (p) => p.name == j['phase'],
      orElse: () => UploadPhase.waiting,
    ),
    problem: j['problem'] as String?,
    file: j['file'] is Map
        ? ChatFile.fromJson((j['file']! as Map).cast<String, Object?>())
        : null,
  );

  /// A local id (not the server's file id).
  final String id;

  /// The copy in the app's private cache (never the picked original).
  final String path;
  final String name;
  final int size;
  final String mime;
  final FileTarget target;
  final DateTime createdAt;

  /// The chat the file goes to as a line, or null for a task attach.
  final String? convKey;

  /// Words sent with the file.
  final String body;
  final num? durationS;
  final bool voiceNote;

  /// The server's file id, once registered.
  final String? fileId;

  /// Google's resumable session (a credential for this one upload: never
  /// logged, never shown).
  final String? sessionUrl;
  final DateTime? sessionEnds;
  final int chunkBytes;

  /// Sessions asked for so far (the server allows 5 per file).
  final int sessions;

  /// Bytes Google holds.
  final int sent;
  final UploadPhase phase;

  /// The line to show when it stopped.
  final String? problem;

  /// The server's FileJSON once ready.
  final ChatFile? file;

  double get progress => size == 0 ? 1 : (sent / size).clamp(0, 1);

  UploadJob copyWith({
    String? fileId,
    String? sessionUrl,
    DateTime? sessionEnds,
    bool clearSession = false,
    int? chunkBytes,
    int? sessions,
    int? sent,
    UploadPhase? phase,
    String? problem,
    bool clearProblem = false,
    ChatFile? file,
  }) => UploadJob(
    id: id,
    path: path,
    name: name,
    size: size,
    mime: mime,
    target: target,
    createdAt: createdAt,
    convKey: convKey,
    body: body,
    durationS: durationS,
    voiceNote: voiceNote,
    fileId: fileId ?? this.fileId,
    sessionUrl: clearSession ? null : sessionUrl ?? this.sessionUrl,
    sessionEnds: clearSession ? null : sessionEnds ?? this.sessionEnds,
    chunkBytes: chunkBytes ?? this.chunkBytes,
    sessions: sessions ?? this.sessions,
    sent: sent ?? this.sent,
    phase: phase ?? this.phase,
    problem: clearProblem ? null : problem ?? this.problem,
    file: file ?? this.file,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'path': path,
    'name': name,
    'size': size,
    'mime': mime,
    'target': target.toJson(),
    'created_at': createdAt.millisecondsSinceEpoch,
    'conv': ?convKey,
    'body': body,
    'duration_s': ?durationS,
    if (voiceNote) 'voice_note': true,
    'file_id': ?fileId,
    'session_url': ?sessionUrl,
    'session_ends': ?sessionEnds?.millisecondsSinceEpoch,
    'chunk_bytes': chunkBytes,
    'sessions': sessions,
    'sent': sent,
    'phase': phase.name,
    'problem': ?problem,
    'file': ?_fileJson(file),
  };

  static Map<String, Object?>? _fileJson(ChatFile? f) => f == null
      ? null
      : {
          'id': f.id,
          'name': f.name,
          'size': f.size,
          'mime': f.mime,
          'kind': f.kind,
          'store': f.store,
          'state': f.state,
          if (f.drive != null) 'drive': {'state': f.drive!.state},
          'duration_s': ?f.durationS,
          'mine': f.mine,
          'available': f.available,
        };

  /// The session URL and the file name stay out of logs and crash reports.
  @override
  String toString() =>
      'UploadJob($id, ${phase.name}, $sent/$size'
      '${sessionUrl == null ? '' : ', session'})';
}

/// The FileJSON a waiting chat line draws until the server's line lands
/// (one builder for an upload and a `/drive` pick): the sender's own,
/// shared, and on Google Drive.
Map<String, Object?> shownFileJson(ChatFile f) => {
  'id': f.id,
  'name': f.name,
  'size': f.size,
  'kind': f.kind,
  'mime': f.mime,
  'store': f.store,
  'drive': {'state': f.drive?.state ?? 'ready'},
  'duration_s': ?f.durationS,
  'mine': true,
  'available': true,
};

/// Where a ready file goes after the bytes are in Drive: a chat line (the
/// outbox) or a task attach. Errors keep the job in [UploadPhase.sending]
/// and it is tried again later; a 4xx refusal (a task gone, private, or
/// full) stops the job with the server's words.
typedef UploadDelivery = Future<void> Function(UploadJob job, ChatFile file);

/// Sends the bytes of files picked on this phone to the company's Drive
/// through the server's one-upload session (BE-05, v18 §3.6). The phone
/// never holds a Google token: the server opens the session, the phone
/// only PUTs bytes to the session URL, then says `drive/done/`.
final class DriveUploads {
  DriveUploads({
    required this.routes,
    required this.transport,
    required this.store,
    required this.storeKey,
    required this.cacheDir,
    required this.deliver,
    DateTime Function()? now,
    Random? random,
    this.allowUrl,
    this.mayRetry,
    Timer Function(Duration wait, void Function() then)? timer,
  }) : _now = now ?? DateTime.now,
       _random = random ?? Random.secure(),
       _timer = timer ?? Timer.new;

  final DriveRoutes routes;
  final UploadTransport transport;
  final KeyValueStore store;

  /// Where the jobs are kept (per app).
  final String storeKey;

  /// The app's cache folder; uploads live in its `uploads/` folder.
  final Future<Directory> Function() cacheDir;
  final UploadDelivery deliver;
  final DateTime Function() _now;
  final Random _random;

  /// Which session URLs take bytes (Google's upload endpoint by default).
  final bool Function(Uri url)? allowUrl;

  /// May a waiting job be tried again on its own now (signed in)? Null:
  /// always.
  final bool Function()? mayRetry;
  final Timer Function(Duration wait, void Function() then) _timer;

  /// Waits before a waiting job is tried again on its own (like the
  /// outbox): 2, 4 … 60 s, then every 60 s until it goes or [keepFor] ends.
  static const List<Duration> retryBackoff = [
    Duration(seconds: 2),
    Duration(seconds: 4),
    Duration(seconds: 8),
    Duration(seconds: 16),
    Duration(seconds: 32),
    Duration(seconds: 60),
  ];

  /// The server allows this many sessions per file.
  static const int maxSessions = 5;

  /// Jobs (and cached copies) older than this are given up.
  static const Duration keepFor = Duration(hours: 24);

  final Map<String, UploadJob> _jobs = {};
  final Map<String, Future<void>> _running = {};
  final StreamController<List<UploadJob>> _changes =
      StreamController.broadcast();

  /// Cancelled while running: nothing more is stored, said done or
  /// delivered for these.
  final Set<String> _cancelled = {};
  final Map<String, UploadAbort> _aborts = {};
  final Map<String, Timer> _timers = {};
  final Map<String, int> _tries = {};
  Future<void>? _loading;

  /// Bumped by [clearAll], so a read still in flight puts nothing back.
  int _epoch = 0;
  bool _closed = false;

  /// Every job still on this phone, oldest first.
  List<UploadJob> get jobs =>
      _jobs.values.toList()..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  /// The jobs after each change.
  Stream<List<UploadJob>> get changes => _changes.stream;

  /// Jobs for one chat, for the thread's waiting file cards.
  List<UploadJob> forChat(String convKey) =>
      jobs.where((j) => j.convKey == convKey).toList();

  /// Jobs for one task.
  List<UploadJob> forTask(int taskId) => jobs
      .where((j) => j.convKey == null && j.target == FileTarget.task(taskId))
      .toList();

  /// Copies [source] into the app's cache, registers it with the server
  /// and starts the upload. Throws [HttpStatusError] when the server
  /// refuses it (403 `files_need_pc` etc.): nothing is kept then.
  Future<UploadJob> start({
    required File source,
    required String name,
    required FileTarget target,
    String mime = '',
    String? convKey,
    String body = '',
    num? durationS,
    bool voiceNote = false,
  }) async {
    await _load();
    final id = _hex(12);
    final dir = await _uploadsDir();
    final safe = name.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), '_');
    final copy = await source.copy(
      '${dir.path}${Platform.pathSeparator}'
      '$id-$safe',
    );
    final size = await copy.length();
    final RegisteredFile reg;
    try {
      reg = await routes.register(
        name: name,
        size: size,
        target: target,
        mime: mime,
        durationS: durationS,
        voiceNote: voiceNote,
      );
    } on Object {
      await _deleteQuietly(copy.path);
      rethrow;
    }
    final up = reg.upload;
    var job = UploadJob(
      id: id,
      path: copy.path,
      name: name,
      size: size,
      mime: mime,
      target: target,
      createdAt: _now().toUtc(),
      convKey: convKey,
      body: body,
      durationS: durationS,
      voiceNote: voiceNote,
      fileId: reg.file.id,
      sessionUrl: up?.sessionUrl,
      sessionEnds: up?.expiresAt,
      chunkBytes: up?.chunkBytes ?? 8 * 1024 * 1024,
      sessions: up == null ? 0 : 1,
      file: reg.file,
    );
    // A file the server already holds (nothing to upload): straight on.
    if (up == null && reg.file.drive?.state == 'ready') {
      job = job.copyWith(phase: UploadPhase.sending, sent: size);
    }
    await _put(job);
    unawaited(run(job.id));
    return job;
  }

  /// Runs one job until it is delivered or has to wait. Never throws.
  Future<void> run(String id) {
    final busy = _running[id];
    if (busy != null) return busy;
    // The callback must not answer the removed future: whenComplete would
    // then wait on itself.
    final f = _drive(id).whenComplete(() {
      _running.remove(id);
      _aborts.remove(id);
      if (!_jobs.containsKey(id)) _cancelled.remove(id);
    });
    _running[id] = f;
    return f;
  }

  /// On start, resume and when the network is back: every job that waits.
  Future<void> resumeAll() async {
    await _load();
    await sweep();
    await Future.wait([
      for (final j in jobs)
        if (j.phase != UploadPhase.failed) run(j.id),
    ]);
  }

  /// Try a stopped job again (a new session if the old one is spent; a
  /// file already in Drive is only delivered again).
  Future<void> retry(String id) async {
    await _load();
    final job = _jobs[id];
    if (job == null) return;
    _tries.remove(id);
    _timers.remove(id)?.cancel();
    final inDrive = job.file?.drive?.state == 'ready' && job.sent >= job.size;
    await _put(
      job.copyWith(
        phase: inDrive ? UploadPhase.sending : UploadPhase.waiting,
        clearProblem: true,
      ),
    );
    await run(id);
  }

  /// The member cancelled: the PUT in flight is stopped, the server is
  /// told and the copy is deleted. A job cancelled mid-upload is never said
  /// done nor delivered.
  Future<void> cancel(String id) async {
    await _load();
    _cancelled.add(id);
    _timers.remove(id)?.cancel();
    _aborts[id]?.abort();
    final job = _jobs[id];
    if (job != null) {
      await _tellFailed(job, 'cancelled');
      await _remove(job);
    }
    if (!_running.containsKey(id)) _cancelled.remove(id);
  }

  /// Gives up jobs older than [keepFor] and deletes stray cached copies.
  Future<void> sweep() async {
    await _load();
    final now = _now();
    for (final j in jobs) {
      if (now.difference(j.createdAt) >= keepFor) {
        await _tellFailed(j, 'other');
        await _remove(j);
      }
    }
    try {
      final dir = await _uploadsDir();
      final keep = {for (final j in _jobs.values) j.path};
      await for (final e in dir.list()) {
        if (e is! File || keep.contains(e.path)) continue;
        final at = (await e.stat()).modified;
        if (now.difference(at) >= keepFor) await _deleteQuietly(e.path);
      }
    } on Object {
      // A cache that can't be read is cleaned by the system.
    }
  }

  /// Sign-out: every job and every cached copy goes (the next person on
  /// this phone must not send the last one's files).
  Future<void> clearAll() async {
    _epoch++;
    for (final a in _aborts.values) {
      a.abort();
    }
    for (final t in _timers.values) {
      t.cancel();
    }
    _cancelled.addAll(_running.keys);
    _timers.clear();
    _tries.clear();
    _jobs.clear();
    _loading = Future<void>.value();
    try {
      await store.delete(storeKey);
    } on Object {
      // Storage blocked: the jobs go with the app's data.
    }
    try {
      final dir = await _uploadsDir();
      if (dir.existsSync()) await dir.delete(recursive: true);
    } on Object {
      // Nothing to clean.
    }
    _emit();
  }

  Future<void> dispose() async {
    _closed = true;
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
    await _changes.close();
  }

  // --- the job -------------------------------------------------------------

  Future<void> _drive(String id) async {
    await _load();
    _timers.remove(id)?.cancel();
    var job = _jobs[id];
    if (job == null ||
        job.phase == UploadPhase.failed ||
        _cancelled.contains(id)) {
      return;
    }
    try {
      if (job.phase != UploadPhase.sending) {
        job = await _upload(job);
        if (job == null) return;
      }
      final file = job.file;
      if (file == null || _cancelled.contains(id)) return;
      try {
        await deliver(job, file);
      } on HttpStatusError catch (e) {
        if (!_refusedForGood(e)) rethrow;
        // A task gone, gone private, or full: the card says why, with
        // Remove (and Try again once the member made room).
        final held = _jobs[id];
        if (held == null) return;
        await _put(
          held.copyWith(
            phase: UploadPhase.failed,
            problem: e.detail != null && e.detail!.isNotEmpty
                ? e.detail
                : "This file couldn't be added. Try again.",
          ),
        );
        await _tellFailedQuietly(held, 'other');
        return;
      }
      await _remove(job);
    } on UploadAborted {
      return;
    } on _Stop catch (s) {
      final held = _jobs[id];
      if (held == null) return;
      if (s.giveUp && held.fileId != null) await _tellFailed(held, s.reason);
      await _put(
        held.copyWith(
          phase: s.giveUp ? UploadPhase.failed : UploadPhase.waiting,
          problem: s.message,
        ),
      );
      if (!s.giveUp) _later(id);
    } on Object catch (e) {
      // Delivery or the server failed: kept, tried again a little later.
      final held = _jobs[id];
      if (held == null) return;
      await _put(
        held.copyWith(
          problem: _say(e),
          phase: held.phase == UploadPhase.uploading
              ? UploadPhase.waiting
              : null,
        ),
      );
      _later(id);
    }
  }

  /// A 4xx that trying again will not change (a 409 or 429 may).
  static bool _refusedForGood(HttpStatusError e) =>
      const {400, 403, 404, 410, 413, 422}.contains(e.statusCode);

  /// Tries a waiting job again after [retryBackoff], while [mayRetry].
  void _later(String id) {
    if (_closed || _cancelled.contains(id)) return;
    final job = _jobs[id];
    if (job == null || job.phase == UploadPhase.failed) return;
    if (!(mayRetry?.call() ?? true)) return;
    final n = (_tries[id] ?? 0) + 1;
    _tries[id] = n;
    final wait = retryBackoff[min(n, retryBackoff.length) - 1];
    _timers.remove(id)?.cancel();
    _timers[id] = _timer(wait, () {
      _timers.remove(id);
      if (_closed || !(mayRetry?.call() ?? true)) return;
      unawaited(run(id));
    });
  }

  /// Uploads [job]'s bytes; answers the job ready to deliver.
  Future<UploadJob?> _upload(UploadJob start) async {
    var job = start;
    final fileId = job.fileId;
    if (fileId == null) {
      throw const _Stop('This file was not registered.', giveUp: true);
    }
    final source = File(job.path);
    if (!source.existsSync()) {
      throw const _Stop('The file is no longer on this phone.', giveUp: true);
    }
    var fresh = false;
    final abort = _aborts[start.id] = UploadAbort();
    for (var round = 0; round < maxSessions + 1; round++) {
      if (job.sessionUrl == null || _expired(job)) {
        job = await _newSession(job);
        fresh = true;
      }
      job = job.copyWith(phase: UploadPhase.uploading, clearProblem: true);
      await _put(job);
      final upload = ResumableUpload(
        transport: transport,
        source: FileUploadSource(source),
        session: Uri.parse(job.sessionUrl!),
        chunkBytes: job.chunkBytes,
        allowUrl: allowUrl,
        abort: abort,
        onProgress: (sent, _) => _progress(start.id, sent),
      );
      try {
        final driveId = await upload.run(from: fresh ? 0 : null);
        // Cancelled while the last piece was on the wire: never said done.
        if (_cancelled.contains(start.id)) throw const UploadAborted();
        final ready = await routes.done(fileId, driveId);
        if (_cancelled.contains(start.id)) {
          await _tellFailedQuietly(job, 'cancelled');
          throw const UploadAborted();
        }
        job = (_jobs[start.id] ?? job).copyWith(
          phase: UploadPhase.sending,
          sent: job.size,
          file: ready,
          clearSession: true,
        );
        await _put(job);
        return job;
      } on UploadSessionGone {
        job = (_jobs[start.id] ?? job).copyWith(clearSession: true, sent: 0);
        fresh = true;
        continue;
      } on UploadInterrupted {
        throw const _Stop('Waiting for the connection to send this file.');
      } on UploadRefused catch (e) {
        throw _Stop(
          "This file couldn't be sent. Try again.",
          giveUp: true,
          reason: e.message.contains('quota') ? 'quota' : 'other',
        );
      } on HttpStatusError catch (e) {
        if (e.code == 'drive_file_mismatch') {
          throw const _Stop(
            "This file couldn't be checked in Drive. Try again.",
            giveUp: true,
          );
        }
        rethrow;
      }
    }
    throw const _Stop("This file couldn't be sent. Try again.", giveUp: true);
  }

  Future<UploadJob> _newSession(UploadJob job) async {
    if (job.sessions >= maxSessions) {
      throw const _Stop("This file couldn't be sent. Try again.", giveUp: true);
    }
    try {
      final s = await routes.session(job.fileId!);
      final next = job.copyWith(
        sessionUrl: s.sessionUrl,
        sessionEnds: s.expiresAt,
        chunkBytes: s.chunkBytes,
        sessions: job.sessions + 1,
        sent: 0,
      );
      await _put(next);
      return next;
    } on HttpStatusError catch (e) {
      if (e.code == 'too_many_tries') {
        throw const _Stop(
          "This file couldn't be sent. Try again.",
          giveUp: true,
        );
      }
      if (e.code == 'drive_disconnected' || e.statusCode == 403) {
        throw _Stop(e.detail ?? "Files can't go to Drive now.", giveUp: true);
      }
      rethrow;
    }
  }

  bool _expired(UploadJob j) {
    final ends = j.sessionEnds;
    // A minute's margin: a session that ends mid-piece is a lost piece.
    return ends != null &&
        !_now().isBefore(ends.subtract(const Duration(minutes: 1)));
  }

  void _progress(String id, int sent) {
    final j = _jobs[id];
    if (j == null || j.sent == sent || _cancelled.contains(id)) return;
    _jobs[id] = j.copyWith(sent: sent);
    _emit();
  }

  Future<void> _tellFailed(UploadJob job, String reason) async {
    if (job.phase == UploadPhase.sending) return;
    await _tellFailedQuietly(job, reason);
  }

  Future<void> _tellFailedQuietly(UploadJob job, String reason) async {
    final id = job.fileId;
    if (id == null) return;
    try {
      await routes.failed(id, reason);
    } on Object {
      // Best effort: the server times the upload out on its own (a file
      // already in Drive answers 409 `already_on_drive`).
    }
  }

  static String _say(Object e) => switch (e) {
    NetworkError() => 'Waiting for the connection to send this file.',
    HttpStatusError(:final detail?) when detail.isNotEmpty => detail,
    _ => "This file couldn't be sent yet. It is tried again.",
  };

  // --- storage -------------------------------------------------------------

  /// One read for every caller: a start() during the read waits for it,
  /// so nothing saves over the stored jobs.
  Future<void> _load() => _loading ??= _read();

  Future<void> _read() async {
    final epoch = _epoch;
    try {
      final raw = await store.read(storeKey);
      if (raw == null || raw.isEmpty || epoch != _epoch) return;
      final list = jsonDecode(raw);
      if (list is! List) return;
      for (final m in list) {
        if (m is! Map) continue;
        try {
          final j = UploadJob.fromJson(m.cast());
          // A job cut off mid-upload waits for its resume.
          _jobs[j.id] = j.phase == UploadPhase.uploading
              ? j.copyWith(phase: UploadPhase.waiting)
              : j;
        } on Object {
          // A job this build can't read is dropped.
        }
      }
    } on Object {
      // Unreadable: start empty.
    }
  }

  Future<void> _put(UploadJob job) async {
    // A cancelled job is never stored again.
    if (_cancelled.contains(job.id)) return;
    _jobs[job.id] = job;
    await _save();
  }

  Future<void> _remove(UploadJob job) async {
    _jobs.remove(job.id);
    _tries.remove(job.id);
    _timers.remove(job.id)?.cancel();
    await _deleteQuietly(job.path);
    await _save();
  }

  Future<void> _save() async {
    _emit();
    try {
      await store.write(
        storeKey,
        jsonEncode([for (final j in jobs) j.toJson()]),
      );
    } on Object {
      // Storage blocked: the job still runs in this session.
    }
  }

  void _emit() {
    if (!_closed) _changes.add(jobs);
  }

  Future<Directory> _uploadsDir() async {
    final base = await cacheDir();
    final dir = Directory('${base.path}${Platform.pathSeparator}uploads');
    if (!dir.existsSync()) await dir.create(recursive: true);
    return dir;
  }

  static Future<void> _deleteQuietly(String path) async {
    try {
      final f = File(path);
      if (f.existsSync()) await f.delete();
    } on Object {
      // Gone already.
    }
  }

  String _hex(int bytes) => [
    for (var i = 0; i < bytes; i++)
      _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();
}

/// Names a file picker leaves in the app's cache: our own `picked-*`
/// copies, file_picker's folder, image_picker's camera files and gallery
/// folders (named from a random UUID) and its resized `scaled_*` copies.
final RegExp _pickerLeftover = RegExp(
  r'^(picked-.*|file_picker|image_picker.*|scaled_.*|'
  r'[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}.*)$',
);

/// Sign-out: every file this app put in its cache for a member goes
/// (uploads waiting for Drive, opened files, picker copies). The next
/// person on this phone must not see or send the last one's files.
Future<void> wipeFileCache(Future<Directory> Function() cacheDir) async {
  final Directory base;
  try {
    base = await cacheDir();
    if (!base.existsSync()) return;
  } on Object {
    return;
  }
  for (final name in const ['uploads', 'opened']) {
    try {
      final d = Directory('${base.path}${Platform.pathSeparator}$name');
      if (d.existsSync()) await d.delete(recursive: true);
    } on Object {
      // Nothing to clean.
    }
  }
  try {
    await for (final e in base.list()) {
      final name = e.uri.pathSegments.where((p) => p.isNotEmpty).last;
      if (!_pickerLeftover.hasMatch(name)) continue;
      try {
        await e.delete(recursive: true);
      } on Object {
        // In use or gone.
      }
    }
  } on Object {
    // A cache that can't be read is cleaned by the system.
  }
}

/// True when [path] is inside [cache] (a picker's copy, safe to delete).
bool isInCache(String path, Directory cache) {
  String norm(String p) {
    final abs = File(p).absolute.path;
    return Platform.isWindows ? abs.replaceAll('/', r'\').toLowerCase() : abs;
  }

  final sep = Platform.pathSeparator;
  final base = norm(cache.path);
  final root = base.endsWith(sep) ? base : '$base$sep';
  return norm(path).startsWith(root);
}

final class _Stop implements Exception {
  const _Stop(this.message, {this.giveUp = false, this.reason = 'other'});

  final String message;
  final bool giveUp;
  final String reason;
}
