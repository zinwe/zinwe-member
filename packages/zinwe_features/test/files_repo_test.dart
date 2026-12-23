// LiveFilesRepo (MB11) over a scripted server: the F1 rules are read again
// after a while or when told, a task refuses a file type before any copy,
// the picker's copy goes once queued, a stopped file never opens from an
// old copy, a link card waits as long as the server asks, and the server's
// words win for a refusal (review a1d #5, #7, #8, #11, #12, #15, #21).
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_core/zinwe_core.dart';
import 'package:zinwe_features/zinwe_features.dart';

typedef _Answer = (int, Object?, Map<String, List<String>>?) Function(
  RequestOptions o,
);

final class _Server implements HttpClientAdapter {
  _Server(this.answer);

  _Answer answer;
  final List<RequestOptions> requests = [];

  List<String> get paths => [for (final r in requests) r.path];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final (status, json, headers) = answer(options);
    return ResponseBody.fromString(
      json == null ? '' : jsonEncode(json),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
        ...?headers,
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

final class _Routes implements DriveRoutes {
  final List<String> calls = [];

  @override
  Future<RegisteredFile> register({
    required String name,
    required int size,
    required FileTarget target,
    String mime = '',
    num? durationS,
    bool voiceNote = false,
  }) async {
    calls.add('register $name');
    // Already in Drive: nothing to upload, so no Google in this test.
    return RegisteredFile(
      file: ChatFile.fromJson({
        'id': 'f-1',
        'name': name,
        'size': size,
        'store': 'drive',
        'drive': {'state': 'ready'},
        'available': true,
      }),
    );
  }

  @override
  Future<FileUpload> session(String fileId) async => throw UnimplementedError();

  @override
  Future<ChatFile> done(String fileId, String driveFileId) async =>
      throw UnimplementedError();

  @override
  Future<void> failed(String fileId, String reason) async {}
}

final class _NoGoogle implements UploadTransport {
  @override
  Future<UploadReply> put(
    Uri session,
    Uint8List bytes, {
    required String contentRange,
    UploadAbort? abort,
  }) async => throw StateError('no upload expected');
}

final class _Downloads implements FileDownloader {
  final List<Uri> got = [];

  @override
  Future<void> download(
    Uri url,
    String savePath, {
    void Function(int received, int total)? onProgress,
  }) async {
    got.add(url);
    File(savePath).writeAsStringSync('0123456789');
  }

  @override
  Future<bool?> online(Uri statusUrl) async => true;
}

Map<String, Object?> _rules({bool connected = true}) => {
  'allowed': true,
  'max_bytes': 104857600,
  'keep_days': 30,
  'send': connected ? 'drive' : 'none',
  'drive': {
    'connected': connected,
    'mode': 'drive',
    'version': 1,
    'rules': <Object?>[],
    'never_drive': ['direct', 'private_task'],
    'can_hold': false,
  },
};

void main() {
  late Directory tmp;
  late Directory cache;
  late _Server server;
  late ZinweHttp http;
  late _Routes routes;
  late DriveUploads uploads;
  late _Downloads downloads;
  late DateTime now;
  var connected = true;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('zinwe_files_');
    cache = Directory('${tmp.path}/cache')..createSync();
    now = DateTime.utc(2026, 12, 23, 10);
    connected = true;
    server = _Server((o) {
      if (o.path == '/api/member/chat/files/') {
        return (200, _rules(connected: connected), null);
      }
      return (404, {'code': 'not_found'}, null);
    });
    http = ZinweHttp(
      baseUrl: Uri.parse('https://dev.backend.zinwe.io'),
      identity: const AppIdentity(
        app: 'zinwe',
        version: '0.1.0',
        build: '1',
        platform: 'android',
      ),
      scheme: AuthScheme.member,
      readToken: () async => 'zm_1',
      retryPolicy: RetryPolicy.none,
      adapter: server,
    );
    routes = _Routes();
    downloads = _Downloads();
    uploads = DriveUploads(
      routes: routes,
      transport: _NoGoogle(),
      store: MemoryKeyValueStore(),
      storeKey: 'k',
      cacheDir: () async => cache,
      deliver: (_, _) async {},
    );
    addTearDown(() async {
      await uploads.dispose();
      await http.close();
      if (tmp.existsSync()) await tmp.delete(recursive: true);
    });
  });

  LiveFilesRepo make() => LiveFilesRepo(
    api: MemberChatApi(http),
    uploads: uploads,
    downloader: downloads,
    cacheDir: () async => cache,
    openFile: (_, _) async {},
    now: () => now,
  );

  PickedFile picked(String name, {bool inCache = true}) {
    final dir = inCache ? cache.path : tmp.path;
    final f = File('$dir${Platform.pathSeparator}picked-1-$name')
      ..writeAsStringSync('0123456789');
    return PickedFile(path: f.path, name: name, size: 10);
  }

  test('#5 the F1 rules are read again after 5 min, or at once when the '
      'Drive changed: a connect shows on the next upload', () async {
    connected = false;
    final repo = make();
    await expectLater(
      repo.upload(picked('a.jpg'), target: const FileTarget.group(7)),
      throwsA(
        isA<FileRefusal>().having(
          (e) => e.message,
          'message',
          'Add files from the Zinwe app on your PC.',
        ),
      ),
    );
    connected = true;
    // Still the old answer inside 5 min.
    expect((await repo.info()).drive?.connected, isFalse);
    now = now.add(const Duration(minutes: 5));
    expect((await repo.info()).drive?.connected, isTrue);

    connected = false;
    expect((await repo.info()).drive?.connected, isTrue);
    repo.forgetInfo();
    expect((await repo.info()).drive?.connected, isFalse);
    expect(
      server.paths.where((p) => p == '/api/member/chat/files/'),
      hasLength(3),
    );
  });

  test('#11 a task refuses a video or a risky name before any copy or '
      'register; a picture goes', () async {
    final repo = make();
    for (final name in ['clip.mp4', 'setup.exe', 'song.mp3']) {
      await expectLater(
        repo.upload(picked(name), target: const FileTarget.task(812)),
        throwsA(
          isA<FileRefusal>().having(
            (e) => e.message,
            'message',
            taskFileRefused,
          ),
        ),
        reason: name,
      );
    }
    expect(routes.calls, isEmpty);
    expect(Directory('${cache.path}/uploads').existsSync(), isFalse);
    await repo.upload(picked('site.jpg'), target: const FileTarget.task(812));
    expect(routes.calls, ['register site.jpg']);
  });

  test('#7 / #15 the picker copy in the cache goes once the queue has its '
      'own; a file outside the cache is never touched', () async {
    final repo = make();
    final inCache = picked('site.jpg');
    await repo.upload(inCache, target: const FileTarget.group(7));
    expect(File(inCache.path).existsSync(), isFalse);
    final outside = picked('plan.pdf', inCache: false);
    await repo.upload(outside, target: const FileTarget.group(7));
    expect(File(outside.path).existsSync(), isTrue);
  });

  test('#12 a stopped file never opens from a copy opened before', () async {
    server.answer = (o) =>
        (200, {'url': 'https://dev.backend.zinwe.io/relay/file/x?t=1'}, null);
    final repo = make();
    final file = ChatFile.fromJson({
      'id': 'f-9',
      'name': 'plan.pdf',
      'size': 10,
      'store': 'drive',
      'drive': {'state': 'ready'},
      'available': true,
    });
    final path = await repo.fetch(file);
    expect(File(path).existsSync(), isTrue);
    final stopped = ChatFile.fromJson({
      'id': 'f-9',
      'name': 'plan.pdf',
      'size': 10,
      'available': false,
    });
    await expectLater(
      repo.fetch(stopped),
      throwsA(isA<FileRefusal>().having((e) => e.gone, 'gone', isTrue)),
    );
    expect(File(path).existsSync(), isFalse, reason: 'the old copy goes');
  });

  test('#12 a link card that the server says to ask later waits its '
      'Retry-After (C43)', () async {
    server.answer = (o) => (
      503,
      {'code': 'busy'},
      {
        'retry-after': ['120'],
      },
    );
    final repo = make();
    const url = 'https://zinwe.io/pricing';
    expect(await repo.preview(url), isNull);
    now = now.add(const Duration(seconds: 60));
    expect(await repo.preview(url), isNull);
    expect(server.requests, hasLength(1), reason: 'still waiting');
    server.answer = (o) =>
        (200, {'title': 'Pricing', 'site': 'zinwe.io', 'icon': ''}, null);
    now = now.add(const Duration(seconds: 61));
    expect((await repo.preview(url))?.title, 'Pricing');
  });

  test('#8 a files_need_pc refusal shows the server words', () {
    const e = HttpStatusError(
      statusCode: 403,
      code: 'files_need_pc',
      detail: 'Pictures are sent from a PC.',
      body: {
        'code': 'files_need_pc',
        'reason': 'rule_pc',
        'detail': 'Pictures are sent from a PC.',
      },
    );
    expect(fileProblem(e, kind: 'image'), 'Pictures are sent from a PC.');
    const bare = HttpStatusError(
      statusCode: 403,
      code: 'files_need_pc',
      body: {'reason': 'direct_chat'},
    );
    expect(fileProblem(bare), refusalText('direct_chat'));
  });

  test('#21 Zinwe Business gets no member file routes (no owner token on '
      '/api/member/)', () async {
    final c = ProviderContainer.test(
      overrides: [
        appEnvironmentProvider.overrideWithValue(
          AppEnvironment.resolve(
            kind: AppKind.business,
            flavorName: 'dev',
            appVersion: '0.1.0',
            buildNumber: '1',
          ),
        ),
      ],
    );
    final repo = c.read(filesRepoProvider);
    expect(repo, isA<NoFilesRepo>());
    await expectLater(repo.search('x'), throwsA(isA<FileRefusal>()));
    expect(await repo.preview('https://zinwe.io/'), isNull);
  });
}
