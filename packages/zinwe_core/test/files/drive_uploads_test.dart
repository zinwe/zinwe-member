// MB11 (BE-05): files picked on the phone go to the company's Drive
// through the server's one-upload session; the phone holds no Google
// token. Fakes for the server routes and for Google.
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

  @override
  Future<UploadReply> put(
    Uri session,
    Uint8List bytes, {
    required String contentRange,
  }) async {
    urls.add(session);
    final key = session.queryParameters['upload_id']!;
    if (gone.contains(key)) return const UploadReply(404);
    ranges.add(contentRange);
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
  var now = DateTime.utc(2026, 12, 23, 10);
  var failDelivery = false;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('zinwe_up_');
    picked = File('${tmp.path}/picked.jpg')
      ..writeAsBytesSync(List.generate(3 * _kib, (i) => i % 251));
    kv = MemoryKeyValueStore();
    routes = FakeRoutes();
    google = FakeGoogle(3 * _kib);
    delivered = [];
    now = DateTime.utc(2026, 12, 23, 10);
    failDelivery = false;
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
      deliver: (job, file) async {
        if (failDelivery) throw StateError('store closed');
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
