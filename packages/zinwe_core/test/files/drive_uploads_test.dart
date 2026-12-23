// MB11 (BE-05): files picked on the phone go to the company's Drive
// through the server's one-upload session; the phone holds no Google
// token. Fakes for the server routes and for Google.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_core/zinwe_core.dart';

import '../support/harness.dart';

const _kib = 256 * 1024;

ChatFile _file(String id, {String state = 'uploading'}) => ChatFile.fromJson({
  'id': id,
  'name': 'site.jpg',
  'size': 3 * _kib,
  'mime': 'image/jpeg',
  'kind': 'image',
  'store': 'drive',
  'state': state,
  'drive': {'state': state},
  'mine': true,
  'available': true,
});

/// The server side: F2 register, F8 session / done / failed.
final class FakeRoutes implements DriveRoutes {
  final List<String> calls = [];
  int sessionCount = 0;
  HttpStatusError? refuseRegister;
  HttpStatusError? refuseSession;

  /// Register answers a file already in Drive with no upload.
  bool alreadyInDrive = false;

  FileUpload _session() {
    sessionCount += 1;
    return FileUpload(
      sessionUrl:
          'https://www.googleapis.com/upload/drive/v3/files?upload_id=s$sessionCount',
      expiresAt: DateTime.utc(2026, 12, 23, 11),
      chunkBytes: _kib,
    );
  }

  @override
  Future<RegisteredFile> register({
    required String name,
    required int size,
    required FileTarget target,
    String mime = '',
    num? durationS,
    bool voiceNote = false,
  }) async {
    calls.add('register $name $size ${jsonEncode(target.toJson())}');
    final no = refuseRegister;
    if (no != null) throw no;
    if (alreadyInDrive) {
      return RegisteredFile(file: _file('f-1', state: 'ready'));
    }
    return RegisteredFile(file: _file('f-1'), upload: _session());
  }

  @override
  Future<FileUpload> session(String fileId) async {
    calls.add('session $fileId');
    final no = refuseSession;
    if (no != null) throw no;
    return _session();
  }

  @override
  Future<ChatFile> done(String fileId, String driveFileId) async {
    calls.add('done $fileId $driveFileId');
    return _file(fileId, state: 'ready');
  }

  @override
  Future<void> failed(String fileId, String reason) async {
    calls.add('failed $fileId $reason');
  }
}

/// Google: keeps bytes per session, drops listed PUTs, forgets sessions.
final class FakeGoogle implements UploadTransport {
  FakeGoogle(this.size);

  final int size;
  final Map<String, int> held = {};
  final Set<String> gone = {};
  final List<String> ranges = [];
  final List<Uri> urls = [];
  int dropAfterPuts = -1;
  int _puts = 0;

  /// Statuses Google answers first, one per PUT (503 = busy).
  final List<int> busy = [];

  /// Holds every byte PUT until completed (a slow line).
  Completer<void>? gate;

  /// Google ends the PUT even after the phone cancelled (it was already
  /// on the wire).
  bool ignoreAbort = false;
  final Completer<void> putStarted = Completer<void>();

  @override
  Future<UploadReply> put(
    Uri session,
    Uint8List bytes, {
    required String contentRange,
    UploadAbort? abort,
  }) async {
    urls.add(session);
    final key = session.queryParameters['upload_id']!;
    if (gone.contains(key)) return const UploadReply(404);
    ranges.add(contentRange);
    if (busy.isNotEmpty && !contentRange.startsWith('bytes */')) {
      return UploadReply(busy.removeAt(0));
    }
    final g = gate;
    if (g != null && !contentRange.startsWith('bytes */')) {
      if (!putStarted.isCompleted) putStarted.complete();
      await Future.any([
        g.future,
        if (abort != null && !ignoreAbort) abort.whenAborted,
      ]);
      if (!ignoreAbort && (abort?.aborted ?? false)) {
        throw const SocketException('cancelled');
      }
    }
    final have = held[key] ?? 0;
    if (contentRange.startsWith('bytes */')) {
      if (have >= size) {
        return const UploadReply(200, json: {'id': 'drive_abcdefghij'});
      }
      return UploadReply(308, range: have == 0 ? null : 'bytes=0-${have - 1}');
    }
    _puts += 1;
    if (dropAfterPuts >= 0 && _puts > dropAfterPuts) {
      throw const SocketException('connection reset');
    }
    final m = RegExp(r'^bytes (\d+)-(\d+)/(\d+)$').firstMatch(contentRange)!;
    expect(int.parse(m.group(1)!), have, reason: 'resumes where Google is');
    held[key] = int.parse(m.group(2)!) + 1;
    if (held[key]! >= size) {
      return const UploadReply(200, json: {'id': 'drive_abcdefghij'});
    }
    return UploadReply(308, range: 'bytes=0-${held[key]! - 1}');
  }
}

void main() {
  late Directory tmp;
  late File picked;
  late MemoryKeyValueStore kv;
  late FakeRoutes routes;
  late FakeGoogle google;
  late List<String> delivered;
  late List<(Duration, void Function())> timers;
  var now = DateTime.utc(2026, 12, 23, 10);
  var failDelivery = false;
  Exception? deliveryError;
  var mayRetry = true;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('zinwe_up_');
    picked = File('${tmp.path}/picked.jpg')
      ..writeAsBytesSync(List.generate(3 * _kib, (i) => i % 251));
    kv = MemoryKeyValueStore();
    routes = FakeRoutes();
    google = FakeGoogle(3 * _kib);
    delivered = [];
    timers = [];
    now = DateTime.utc(2026, 12, 23, 10);
    failDelivery = false;
    deliveryError = null;
    mayRetry = true;
  });

  tearDown(() async {
    if (tmp.existsSync()) await tmp.delete(recursive: true);
  });

  DriveUploads make() {
    final up = DriveUploads(
      routes: routes,
      transport: google,
      store: kv,
      storeKey: 'zinwe.zinwe.drive_uploads',
      cacheDir: () async => Directory('${tmp.path}/cache'),
      now: () => now,
      mayRetry: () => mayRetry,
      timer: (wait, then) {
        timers.add((wait, then));
        return _NoTimer();
      },
      deliver: (job, file) async {
        if (failDelivery) throw StateError('store closed');
        final e = deliveryError;
        if (e != null) throw e;
        delivered.add(
          '${job.convKey ?? job.target.kind} ${file.id} '
          '${file.state} "${job.body}"',
        );
      },
    );
    addTearDown(up.dispose);
    return up;
  }

  Future<void> settle(DriveUploads up) async {
    for (var i = 0; i < 20; i++) {
      await pumpEventQueue();
      if (up.jobs.every((j) => j.phase != UploadPhase.uploading)) return;
    }
  }

  test('registers with a target, sends 256 KiB pieces to the session, says '
      'done, then delivers the line; the cached copy goes', () async {
    final up = make();
    final job = await up.start(
      source: picked,
      name: 'site.jpg',
      mime: 'image/jpeg',
      target: const FileTarget.group(7),
      convKey: 'g7',
      body: 'Wall done',
    );
    expect(job.path, isNot(picked.path), reason: 'a private copy is sent');
    await up.run(job.id);
    expect(routes.calls, [
      'register site.jpg ${3 * _kib} {"kind":"group","id":7}',
      'done f-1 drive_abcdefghij',
    ]);
    expect(google.ranges, [
      'bytes */${3 * _kib}',
      'bytes 0-${_kib - 1}/${3 * _kib}',
      'bytes $_kib-${2 * _kib - 1}/${3 * _kib}',
      'bytes ${2 * _kib}-${3 * _kib - 1}/${3 * _kib}',
    ]);
    expect(google.urls.every((u) => u.host == 'www.googleapis.com'), isTrue);
    expect(delivered, ['g7 f-1 ready "Wall done"']);
    expect(up.jobs, isEmpty);
    expect(File(job.path).existsSync(), isFalse);
    expect(picked.existsSync(), isTrue, reason: 'the original is untouched');
  });

  test('a dropped connection waits; after an app kill the job resumes from '
      'what Google holds, with the same session', () async {
    google.dropAfterPuts = 1;
    final first = make();
    final job = await first.start(
      source: picked,
      name: 'site.jpg',
      target: const FileTarget.task(812),
    );
    await first.run(job.id);
    final waiting = first.jobs.single;
    expect(waiting.phase, UploadPhase.waiting);
    expect(waiting.problem, contains('connection'));
    expect(kv.values['zinwe.zinwe.drive_uploads'], contains('session_url'));
    expect(waiting.toString(), isNot(contains('googleapis')));

    // The app is killed; a new run reads the job back.
    google.dropAfterPuts = -1;
    final again = make();
    await again.resumeAll();
    expect(routes.sessionCount, 1, reason: 'the first session still works');
    expect(
      google.ranges.where((r) => r.startsWith('bytes */')),
      hasLength(2),
      reason: 'a status check before resuming',
    );
    expect(google.ranges.last, 'bytes ${2 * _kib}-${3 * _kib - 1}/${3 * _kib}');
    expect(delivered, ['task f-1 ready ""']);
    expect(again.jobs, isEmpty);
  });

  test('a session Google forgot (404) gets a new one from the server and '
      'starts again from 0; a session past its hour too', () async {
    final up = make();
    google.gone.add('s1');
    final job = await up.start(
      source: picked,
      name: 'site.jpg',
      target: const FileTarget.admin(),
      convKey: 'admin',
    );
    await up.run(job.id);
    expect(routes.calls, contains('session f-1'));
    expect(google.ranges.first, 'bytes 0-${_kib - 1}/${3 * _kib}');
    expect(delivered, ['admin f-1 ready ""']);

    // Past the hour: a new session without asking Google first.
    routes.calls.clear();
    final late = await up.start(
      source: picked,
      name: 'site.jpg',
      target: const FileTarget.group(7),
      convKey: 'g7',
    );
    now = DateTime.utc(2026, 12, 23, 11);
    await up.run(late.id);
    expect(routes.calls, contains('session f-1'));
  });

  test('five sessions spent: given up, the server is told, the card says '
      'try again', () async {
    final up = make();
    google.gone.addAll(['s1', 's2', 's3', 's4', 's5', 's6']);
    final job = await up.start(
      source: picked,
      name: 'site.jpg',
      target: const FileTarget.group(7),
      convKey: 'g7',
    );
    await up.run(job.id);
    final held = up.jobs.single;
    expect(held.phase, UploadPhase.failed);
    expect(held.problem, "This file couldn't be sent. Try again.");
    expect(routes.sessionCount, DriveUploads.maxSessions);
    expect(routes.calls.last, 'failed f-1 other');
    expect(delivered, isEmpty);
  });

  test(
    'F2 refusal (files_need_pc) keeps nothing and throws for the screen',
    () async {
      routes.refuseRegister = const HttpStatusError(
        statusCode: 403,
        code: 'files_need_pc',
        detail:
            'Files in a direct chat are sent from the Zinwe app on your PC.',
      );
      final up = make();
      await expectLater(
        up.start(
          source: picked,
          name: 'site.jpg',
          target: const FileTarget.direct(3),
          convKey: 'g3',
        ),
        throwsA(isA<HttpStatusError>()),
      );
      expect(up.jobs, isEmpty);
      final uploads = Directory('${tmp.path}/cache/uploads');
      expect(uploads.listSync(), isEmpty);
    },
  );

  test('a delivery that fails keeps the ready file and sends it on the next '
      'resume, without uploading again', () async {
    failDelivery = true;
    final up = make();
    final job = await up.start(
      source: picked,
      name: 'site.jpg',
      target: const FileTarget.group(7),
      convKey: 'g7',
    );
    await up.run(job.id);
    expect(up.jobs.single.phase, UploadPhase.sending);
    final puts = google.ranges.length;
    failDelivery = false;
    await up.resumeAll();
    expect(google.ranges.length, puts);
    expect(delivered, ['g7 f-1 ready ""']);
  });

  test('cancel tells the server; jobs older than 24 h are given up; '
      'sign-out wipes every job and cached copy', () async {
    google.dropAfterPuts = 0;
    final up = make();
    final a = await up.start(
      source: picked,
      name: 'a.jpg',
      target: const FileTarget.group(7),
      convKey: 'g7',
    );
    await settle(up);
    await up.cancel(a.id);
    expect(routes.calls.last, 'failed f-1 cancelled');
    expect(up.jobs, isEmpty);

    await up.start(
      source: picked,
      name: 'b.jpg',
      target: const FileTarget.group(7),
      convKey: 'g7',
    );
    await settle(up);
    now = now.add(DriveUploads.keepFor);
    await up.sweep();
    expect(up.jobs, isEmpty);
    expect(routes.calls.last, 'failed f-1 other');

    now = DateTime.utc(2026, 12, 23, 10);
    await up.start(
      source: picked,
      name: 'c.jpg',
      target: const FileTarget.group(7),
      convKey: 'g7',
    );
    await settle(up);
    await up.clearAll();
    expect(up.jobs, isEmpty);
    expect(kv.values.containsKey('zinwe.zinwe.drive_uploads'), isFalse);
    expect(Directory('${tmp.path}/cache/uploads').existsSync(), isFalse);
  });

  test('a session URL that is not Google upload takes no byte', () async {
    final up = DriveUploads(
      routes: _EvilRoutes(),
      transport: google,
      store: kv,
      storeKey: 'k',
      cacheDir: () async => Directory('${tmp.path}/cache'),
      deliver: (_, _) async => delivered.add('x'),
    );
    addTearDown(up.dispose);
    final job = await up.start(
      source: picked,
      name: 'site.jpg',
      target: const FileTarget.group(7),
      convKey: 'g7',
    );
    await up.run(job.id);
    expect(google.urls, isEmpty);
    expect(up.jobs.single.phase, UploadPhase.failed);
    expect(delivered, isEmpty);
  });

  test('signing out wipes every waiting upload, its session URL and the '
      'opened files', () async {
    final cache = Directory('${tmp.path}/cache');
    Directory('${cache.path}/opened').createSync(recursive: true);
    File('${cache.path}/opened/plan.pdf').writeAsStringSync('x');
    google.dropAfterPuts = 0;
    final c = makeContainer(
      tokens: MemoryTokenStore('zm_1'),
      store: kv,
      serverSignOut: () async {},
      overrides: [
        fileCacheDirProvider.overrideWithValue(() async => cache),
        driveRoutesProvider.overrideWithValue(routes),
        uploadTransportProvider.overrideWithValue(google),
      ],
    );
    await c.read(sessionControllerProvider.future);
    final up = c.read(driveUploadsProvider);
    await up.start(
      source: picked,
      name: 'site.jpg',
      target: const FileTarget.group(7),
      convKey: 'g7',
    );
    await settle(up);
    expect(kv.values['zinwe.zinwe.drive_uploads'], contains('session_url'));

    await c.read(sessionControllerProvider.notifier).signOut();
    await pumpEventQueue();
    expect(up.jobs, isEmpty);
    expect(kv.values.containsKey('zinwe.zinwe.drive_uploads'), isFalse);
    expect(Directory('${cache.path}/uploads').existsSync(), isFalse);
    expect(Directory('${cache.path}/opened').existsSync(), isFalse);
  });

  group('a1d review fixes', () {
    test('#1 cancel while the last PUT is on the wire: the PUT is stopped, '
        'never said done, never delivered, never stored again', () async {
      google.gate = Completer<void>();
      final up = make();
      final job = await up.start(
        source: picked,
        name: 'site.jpg',
        target: const FileTarget.group(7),
        convKey: 'g7',
      );
      await google.putStarted.future;
      await up.cancel(job.id);
      google.gate!.complete();
      await up.run(job.id);
      await pumpEventQueue();
      expect(routes.calls, isNot(contains(startsWith('done'))));
      expect(routes.calls.last, 'failed f-1 cancelled');
      expect(delivered, isEmpty);
      expect(up.jobs, isEmpty);
      expect(kv.values['zinwe.zinwe.drive_uploads'], '[]');
    });

    test('#1 Google finishes the PUT the phone cancelled: still no done and '
        'no line (a photo under 8 MiB is one PUT)', () async {
      google
        ..gate = Completer<void>()
        ..ignoreAbort = true;
      final up = make();
      final job = await up.start(
        source: picked,
        name: 'site.jpg',
        target: const FileTarget.group(7),
        convKey: 'g7',
      );
      await google.putStarted.future;
      final cancel = up.cancel(job.id);
      google.gate!.complete();
      await cancel;
      await up.run(job.id);
      await pumpEventQueue();
      expect(routes.calls, isNot(contains(startsWith('done'))));
      expect(delivered, isEmpty);
      expect(up.jobs, isEmpty);
    });

    test('#2 Google busy (503): the job waits, is tried again on its own '
        'after 2 s with no network event, and finishes', () async {
      google.busy.add(503);
      final up = make();
      final job = await up.start(
        source: picked,
        name: 'site.jpg',
        target: const FileTarget.group(7),
        convKey: 'g7',
      );
      await up.run(job.id);
      final waiting = up.jobs.single;
      expect(waiting.phase, UploadPhase.waiting);
      expect(waiting.problem, isNotNull);
      expect(timers.single.$1, const Duration(seconds: 2));

      timers.single.$2();
      await up.run(job.id);
      expect(delivered, ['g7 f-1 ready ""']);
      expect(up.jobs, isEmpty);
    });

    test('#2 the back-off grows to 60 s and stops while signed out', () async {
      google.busy.addAll(List.filled(8, 503));
      final up = make();
      final job = await up.start(
        source: picked,
        name: 'site.jpg',
        target: const FileTarget.group(7),
        convKey: 'g7',
      );
      await up.run(job.id);
      for (var i = 0; i < 6; i++) {
        timers.last.$2();
        await up.run(job.id);
      }
      expect(timers.map((t) => t.$1.inSeconds), [2, 4, 8, 16, 32, 60, 60]);
      mayRetry = false;
      timers.last.$2();
      await up.run(job.id);
      expect(timers, hasLength(7), reason: 'no new try while signed out');
    });

    test('#16 a task attach refused for good (400 wrong_target) stops the '
        'job with the server words, tells the server, Try again re-sends '
        'without a new upload', () async {
      deliveryError = const HttpStatusError(
        statusCode: 400,
        code: 'wrong_target',
        detail: 'This task is private now.',
      );
      final up = make();
      final job = await up.start(
        source: picked,
        name: 'site.jpg',
        target: const FileTarget.task(812),
      );
      await up.run(job.id);
      final held = up.jobs.single;
      expect(held.phase, UploadPhase.failed);
      expect(held.problem, 'This task is private now.');
      expect(routes.calls.last, 'failed f-1 other');
      expect(timers, isEmpty, reason: 'no automatic try for a 4xx');

      deliveryError = null;
      final puts = google.ranges.length;
      await up.retry(job.id);
      expect(google.ranges.length, puts);
      expect(delivered, ['task f-1 ready ""']);
    });

    test(
      '#16 a 409 or 5xx on delivery stays waiting and is tried again',
      () async {
        deliveryError = const HttpStatusError(statusCode: 503);
        final up = make();
        final job = await up.start(
          source: picked,
          name: 'site.jpg',
          target: const FileTarget.task(812),
        );
        await up.run(job.id);
        expect(up.jobs.single.phase, UploadPhase.sending);
        expect(timers, hasLength(1));
      },
    );

    test('#10 a file the server already holds in Drive is delivered with no '
        'upload and no session', () async {
      routes.alreadyInDrive = true;
      final up = make();
      final job = await up.start(
        source: picked,
        name: 'site.jpg',
        target: const FileTarget.group(7),
        convKey: 'g7',
      );
      await up.run(job.id);
      expect(google.ranges, isEmpty);
      expect(routes.calls, isNot(contains(startsWith('session'))));
      expect(delivered, ['g7 f-1 ready ""']);
    });

    test(
      '#10 a start during the first slow read keeps the stored jobs',
      () async {
        google.dropAfterPuts = 0;
        final first = make();
        await first.start(
          source: picked,
          name: 'a.jpg',
          target: const FileTarget.group(7),
          convKey: 'g7',
        );
        await settle(first);
        final stored = kv.values['zinwe.zinwe.drive_uploads']!;
        final old = (jsonDecode(stored) as List).single as Map;

        final slow = _SlowReadStore({'zinwe.zinwe.drive_uploads': stored});
        final again = DriveUploads(
          routes: routes,
          transport: google,
          store: slow,
          storeKey: 'zinwe.zinwe.drive_uploads',
          cacheDir: () async => Directory('${tmp.path}/cache'),
          timer: (_, _) => _NoTimer(),
          deliver: (_, _) async {},
        );
        addTearDown(again.dispose);
        final a = again.start(
          source: picked,
          name: 'b.jpg',
          target: const FileTarget.group(7),
          convKey: 'g7',
        );
        final b = again.sweep();
        await pumpEventQueue();
        slow.release.complete();
        await Future.wait([a, b]);
        await settle(again);
        final ids = [
          for (final j
              in jsonDecode(slow.values['zinwe.zinwe.drive_uploads']!) as List)
            (j as Map)['id'],
        ];
        expect(ids, contains(old['id']));
        expect(ids, hasLength(2));
      },
    );

    test('#19 a job printed in a log carries no file name and no session', () {
      final job = UploadJob(
        id: 'j1',
        path: '/c/uploads/j1-Salary slip.pdf',
        name: 'Salary slip.pdf',
        size: 10,
        target: const FileTarget.group(1),
        createdAt: DateTime.utc(2026, 12, 23),
        sessionUrl: 'https://www.googleapis.com/upload/x?upload_id=secret',
      );
      expect(job.toString(), isNot(contains('Salary')));
      expect(job.toString(), isNot(contains('secret')));
      expect(job.toString(), contains('j1'));
    });

    test('#4 the waiting line drawn from an upload is shared and on Drive', () {
      final shown = shownFileJson(_file('f-1', state: 'ready'));
      final back = ChatFile.fromJson(shown);
      expect(back.available, isTrue);
      expect(back.drive?.state, 'ready');
      expect(back.mine, isTrue);
    });

    test('isInCache only answers true for the app cache', () {
      final cache = Directory('${tmp.path}/cache');
      expect(isInCache('${cache.path}/picked-1-a.txt', cache), isTrue);
      expect(isInCache('${tmp.path}/picked.jpg', cache), isFalse);
      expect(isInCache('${tmp.path}/cache2/x', cache), isFalse);
    });
  });

  test('a job reads back from storage as it was written', () {
    final job = UploadJob(
      id: 'j1',
      path: '/c/uploads/j1-a.ogg',
      name: 'a.ogg',
      size: 10,
      target: const FileTarget.newTask(personal: false),
      createdAt: DateTime.utc(2026, 12, 23),
      durationS: 4,
      voiceNote: true,
      fileId: 'f',
      sessionUrl: 'https://www.googleapis.com/upload/x',
      sessionEnds: DateTime.utc(2026, 12, 23, 1),
      sessions: 2,
      sent: 5,
      phase: UploadPhase.sending,
      file: _file('f', state: 'ready'),
    );
    final back = UploadJob.fromJson(
      jsonDecode(jsonEncode(job.toJson())) as Map<String, Object?>,
    );
    expect(back.toJson(), job.toJson());
    expect(back.file?.drive?.state, 'ready');
    expect(back.progress, 0.5);
  });
}

/// A timer the test fires by hand.
final class _NoTimer implements Timer {
  @override
  bool get isActive => false;

  @override
  int get tick => 0;

  @override
  void cancel() {}
}

/// A store whose first read is slow (a Keystore waking up).
final class _SlowReadStore implements KeyValueStore {
  _SlowReadStore(this.values);

  final Map<String, String> values;
  final Completer<void> release = Completer<void>();

  @override
  Future<String?> read(String key) async {
    await release.future;
    return values[key];
  }

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

final class _EvilRoutes extends FakeRoutes {
  @override
  Future<RegisteredFile> register({
    required String name,
    required int size,
    required FileTarget target,
    String mime = '',
    num? durationS,
    bool voiceNote = false,
  }) async => RegisteredFile(
    file: _file('f-1'),
    upload: const FileUpload(sessionUrl: 'https://evil.example/upload/x'),
  );
}
