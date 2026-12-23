import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:test/test.dart';
import 'package:zinwe_api/zinwe_api.dart';

import 'support/fake_adapter.dart';

/// FileJSON as the v1.8 backend sends it (`z_chat/files.py` `file_json`,
/// be-drive 2b02b99): the round-1 keys plus store / drive / opens.
Map<String, Object?> driveFile({
  String id = '7f0c1d2e-1111-4222-8333-944455556666',
  String state = 'uploading',
  String name = 'invoice-1142.pdf',
}) => {
  'id': id,
  'name': name,
  'size': 81234,
  'mime': 'application/pdf',
  'kind': 'document',
  'caption': '',
  'risky': false,
  'batch_id': null,
  'width': null,
  'height': null,
  'duration_s': null,
  'thumb_url': null,
  'sender': {'name': 'Karan Mehta', 'first_name': 'Karan'},
  'mine': true,
  'available': true,
  'state': 'ok',
  'created_at': '2026-12-10T09:30:01Z',
  'expires_at': null,
  'expired': false,
  'store': 'drive',
  'drive': {'state': state},
  'opens': state == 'ready' ? 'anywhere' : 'no',
  'state_at': '2026-12-10T09:30:01Z',
  'stopped_by': null,
};

const session =
    'https://www.googleapis.com/upload/drive/v3/files?uploadType=resumable&upload_id=ADPycd';

void main() {
  group('FileJSON v1.8', () {
    test('Drive fields parse; an old FileJSON reads as a PC file', () {
      final f = ChatFile.fromJson(driveFile(state: 'ready'));
      expect(f.onDrive, isTrue);
      expect(f.drive?.state, 'ready');
      expect(f.opens, 'anywhere');
      expect(f.uploading, isFalse);
      expect(ChatFile.fromJson(driveFile()).uploading, isTrue);
      final old = ChatFile.fromJson({'id': 'x', 'name': 'a.png'});
      expect(old.store, 'pc');
      expect(old.drive, isNull);
      expect(old.opens, '');
    });

    test('a voice note needs kind audio, a length and a voice name', () {
      ChatFile f(String name, String kind, num? d) => ChatFile.fromJson({
        'id': 'v',
        'name': name,
        'kind': kind,
        'duration_s': d,
      });
      expect(f('Voice note.webm', 'audio', 14.2).isVoiceNote, isTrue);
      expect(f('Voice note.ogg', 'audio', 3).isVoiceNote, isTrue);
      expect(f('song.mp3', 'audio', 200).isVoiceNote, isFalse);
      expect(f('Voice note.webm', 'audio', null).isVoiceNote, isFalse);
      expect(f('Voice note.webm', 'video', 4).isVoiceNote, isFalse);
    });
  });

  group('decideStore (v18 §3.5, a phone never holds)', () {
    const rules = DriveRules(
      connected: true,
      rules: [
        DriveRule(kinds: ['video'], overMb: 100, then: 'pc'),
      ],
    );

    test(
      'Drive off, a direct chat, a private or new personal task: refused',
      () {
        expect(
          decideStore(
            rules: const DriveRules(),
            kind: 'image',
            size: 10,
            target: const FileTarget.group(3),
          ).reason,
          'no_drive',
        );
        expect(
          decideStore(
            rules: null,
            kind: 'image',
            size: 10,
            target: const FileTarget.group(3),
          ).refused,
          isTrue,
        );
        final direct = decideStore(
          rules: rules,
          kind: 'image',
          size: 10,
          target: const FileTarget.direct(9),
        );
        expect(direct.reason, 'direct_chat');
        expect(
          direct.detail,
          'Files in a direct chat are sent from the Zinwe app on your PC.',
        );
        expect(
          decideStore(
            rules: rules,
            kind: 'image',
            size: 10,
            target: const FileTarget.task(4),
            privateTask: true,
          ).reason,
          'private_task',
        );
        expect(
          decideStore(
            rules: rules,
            kind: 'image',
            size: 10,
            target: const FileTarget.newTask(personal: true),
          ).reason,
          'private_task',
        );
      },
    );

    test('the first matching rule wins; exactly the limit stays on Drive', () {
      const mb = 1048576;
      final big = decideStore(
        rules: rules,
        kind: 'video',
        size: 100 * mb + 1,
        target: const FileTarget.group(3),
      );
      expect(big.refused, isTrue);
      expect(big.detail, 'Videos over 100 MB are sent from a PC.');
      expect(
        decideStore(
          rules: rules,
          kind: 'video',
          size: 100 * mb,
          target: const FileTarget.group(3),
        ).refused,
        isFalse,
      );
      expect(
        decideStore(
          rules: rules,
          kind: 'image',
          size: 900 * mb,
          target: const FileTarget.admin(),
        ).refused,
        isFalse,
      );
    });

    test('ask becomes Drive for a phone; mode pc is refused', () {
      expect(
        decideStore(
          rules: const DriveRules(connected: true, mode: 'ask'),
          kind: 'image',
          size: 1,
          target: const FileTarget.group(1),
        ).refused,
        isFalse,
      );
      expect(
        decideStore(
          rules: const DriveRules(connected: true, mode: 'pc'),
          kind: 'image',
          size: 1,
          target: const FileTarget.group(1),
        ).reason,
        'rule_pc',
      );
    });

    test('rule_pc with no size says the kind, as the server does (rules.py '
        'refusal); a private note has its own words', () {
      expect(
        refusalText('rule_pc', kind: 'image'),
        'Pictures are sent from a PC.',
      );
      expect(refusalText('rule_pc'), 'Files are sent from a PC.');
      expect(
        refusalText('rule_pc', kind: 'video', overMb: 25),
        'Videos over 25 MB are sent from a PC.',
      );
      expect(
        refusalText('private_note'),
        'Files on a private note stay on your PC.',
      );
      expect(
        refusalText('no_drive'),
        'Add files from the Zinwe app on your PC.',
      );
    });

    test('a task takes pictures, documents and files, never video, sound or '
        'a risky name (task_service FILE_KINDS)', () {
      expect(taskFileKinds, {'image', 'document', 'file'});
      expect(taskTakesFile('site.jpg'), isTrue);
      expect(taskTakesFile('plan.pdf'), isTrue);
      expect(taskTakesFile('data.bin'), isTrue);
      expect(taskTakesFile('clip.mp4'), isFalse);
      expect(taskTakesFile('song.mp3'), isFalse);
      expect(taskTakesFile('Voice.webm', 'audio/webm'), isFalse);
      expect(taskTakesFile('setup.exe'), isFalse);
    });

    test('kinds as the server reads them', () {
      expect(fileKindOf('a.JPG'), 'image');
      expect(fileKindOf('Voice note.webm', 'audio/webm;codecs=opus'), 'audio');
      expect(fileKindOf('clip.webm'), 'video');
      expect(fileKindOf('notes.md'), 'document');
      expect(fileKindOf('setup.exe', 'image/png'), 'file');
      expect(fileKindOf('logo.svg', 'image/svg+xml'), 'file');
      expect(fileKindOf('blob', 'image/heic'), 'image');
      expect(isRiskyName('x.BAT'), isTrue);
    });
  });

  group('FileTarget', () {
    test('JSON both ways', () {
      expect(const FileTarget.group(12).toJson(), {'kind': 'group', 'id': 12});
      expect(const FileTarget.admin().toJson(), {'kind': 'admin', 'id': null});
      expect(const FileTarget.newTask(personal: false).toJson(), {
        'kind': 'new_task',
        'personal': false,
      });
      for (final t in const [
        FileTarget.group(1),
        FileTarget.direct(2),
        FileTarget.admin(),
        FileTarget.task(3),
        FileTarget.newTask(personal: true),
      ]) {
        expect(FileTarget.fromJson(t.toJson()), t);
      }
      expect(FileTarget.fromJson({'kind': 'note', 'id': 1}), isNull);
    });
  });

  group('member file routes F2, F8, F9, C43', () {
    test('F2 registers with a target, no local_ref; reads upload', () async {
      final h = Harness()
        ..adapter.reply(201, {
          ...driveFile(),
          'upload': {
            'session_url': session,
            'expires_at': '2026-12-10T10:30:01Z',
            'chunk_bytes': 8388608,
          },
        });
      final reg = await MemberChatApi(h.http).registerFile(
        name: 'invoice-1142.pdf',
        size: 81234,
        mime: 'application/pdf',
        target: const FileTarget.group(12),
      );
      expect(reg.file.uploading, isTrue);
      expect(reg.upload?.sessionUrl, session);
      expect(reg.upload?.chunkBytes, 8388608);
      expect('${reg.upload}', isNot(contains('upload_id')));
      final sent = h.adapter.last;
      expect(sent.method, 'POST');
      expect(sent.path, '/api/member/chat/files/');
      final body = sent.data as Map<String, Object?>;
      expect(body['target'], {'kind': 'group', 'id': 12});
      expect(body.containsKey('local_ref'), isFalse);
      expect(body.containsKey('voice_note'), isFalse);
    });

    test('F2 403 files_need_pc keeps its reason', () async {
      final h = Harness()
        ..adapter.reply(403, {
          'code': 'files_need_pc',
          'reason': 'direct_chat',
          'detail':
              'Files in a direct chat are sent from the Zinwe app on your PC.',
        });
      await expectLater(
        MemberChatApi(h.http).registerFile(
          name: 'a.png',
          size: 1,
          target: const FileTarget.direct(4),
        ),
        throwsA(
          isA<HttpStatusError>().having((e) => e.code, 'code', 'files_need_pc'),
        ),
      );
    });

    test('F8 session, done, failed', () async {
      final h = Harness()
        ..adapter.reply(200, {
          'session_url': session,
          'expires_at': '2026-12-10T10:30:01Z',
          'chunk_bytes': 262144,
        })
        ..adapter.reply(200, driveFile(state: 'ready'))
        ..adapter.reply(200, driveFile(state: 'failed'));
      final api = MemberChatApi(h.http);
      final s = await api.driveSession('f-1');
      expect(s.chunkBytes, 262144);
      expect(h.adapter.last.path, '/api/member/chat/files/f-1/drive/session/');
      final done = await api.driveDone('f-1', '1AbCdEfGhIjK');
      expect(done.drive?.state, 'ready');
      expect(h.adapter.last.data, {'drive_file_id': '1AbCdEfGhIjK'});
      await api.driveFailed('f-1', 'network');
      expect(h.adapter.last.path, '/api/member/chat/files/f-1/drive/failed/');
      expect(h.adapter.last.data, {'reason': 'network'});
    });

    test('F9 search rows; C5 / A2 send file_ref', () async {
      final h = Harness()
        ..adapter.reply(200, {
          'results': [
            {
              'file': driveFile(state: 'ready'),
              'place': {'kind': 'group', 'id': 12, 'name': 'Design'},
              'shared_at': '2026-12-09T11:02:00Z',
            },
          ],
        })
        ..adapter.reply(201, {
          'id': 90,
          'by': {'kind': 'member', 'member_id': 7, 'name': 'Karan'},
          'body': 'Signed copy',
          'at': '2026-12-10T09:30:00Z',
        })
        ..adapter.reply(201, {'id': 5, 'sender': 'member'});
      final api = MemberChatApi(h.http);
      final hits = await api.searchFiles(q: 'invoice', limit: 20);
      expect(hits.single.place?.name, 'Design');
      expect(hits.single.file.opens, 'anywhere');
      expect(h.adapter.last.path, '/api/member/chat/files/search/');
      expect(h.adapter.last.queryParameters, {'q': 'invoice', 'limit': 20});
      await api.send(12, body: 'Signed copy', fileRef: 'f-9', clientRef: 'c1');
      expect(h.adapter.last.data, {
        'body': 'Signed copy',
        'file_ref': 'f-9',
        'client_ref': 'c1',
      });
      await api.sendToOwner(body: '', fileRef: 'f-9');
      expect((h.adapter.last.data as Map)['file_ref'], 'f-9');
    });

    test('C43 link preview', () async {
      final h = Harness()
        ..adapter.reply(200, {
          'title': 'Zinwe',
          'site': 'zinwe.io',
          'icon': '',
        });
      final p = await MemberChatApi(h.http).linkPreview('https://zinwe.io/');
      expect(p.site, 'zinwe.io');
      expect(h.adapter.last.path, '/api/chat/preview/');
      expect(h.adapter.last.queryParameters, {'url': 'https://zinwe.io/'});
    });

    test('T4 attach takes a file id or a Drive ref, never both', () async {
      final h = Harness()..adapter.reply(200, {'id': 3, 'rev': 2});
      final api = TasksApi(h.http);
      await api.attachJson(3, fileRef: 'f-9');
      expect(h.adapter.last.data, {'file_ref': 'f-9'});
      expect(() => api.attachJson(3), throwsArgumentError);
      expect(
        () => api.attachJson(3, fileId: 'a', fileRef: 'b'),
        throwsArgumentError,
      );
    });
  });

  group('ResumableUpload (v18 §3.6 client upload)', () {
    Uint8List bytes(int n) =>
        Uint8List.fromList(List.generate(n, (i) => i % 251));

    test('sends 256 KiB pieces in order and answers the Drive id', () async {
      final google = FakeGoogle(size: 600 * 1024);
      final up = ResumableUpload(
        transport: google,
        source: BytesUploadSource(bytes(600 * 1024)),
        session: Uri.parse(session),
        chunkBytes: 262144,
      );
      expect(await up.run(from: 0), '1AbCdEfGhIjKlMn');
      expect(google.ranges, [
        'bytes 0-262143/614400',
        'bytes 262144-524287/614400',
        'bytes 524288-614399/614400',
      ]);
      expect(google.received, bytes(600 * 1024));
    });

    test('a dropped piece resumes from what Google holds', () async {
      final google = FakeGoogle(size: 600 * 1024)..dropAt = {1};
      final source = BytesUploadSource(bytes(600 * 1024));
      final first = ResumableUpload(
        transport: google,
        source: source,
        session: Uri.parse(session),
        chunkBytes: 262144,
      );
      await expectLater(first.run(from: 0), throwsA(isA<UploadInterrupted>()));
      // The next run (say after the app came back) asks first: bytes */size.
      final progress = <int>[];
      final again = ResumableUpload(
        transport: google,
        source: source,
        session: Uri.parse(session),
        chunkBytes: 262144,
        onProgress: (sent, _) => progress.add(sent),
      );
      expect(await again.run(), '1AbCdEfGhIjKlMn');
      expect(google.ranges.where((r) => r == 'bytes */614400'), hasLength(1));
      expect(progress.first, 262144);
      expect(google.received, bytes(600 * 1024));
    });

    test('status after the last byte already landed gives the id', () async {
      final google = FakeGoogle(size: 10)..complete = true;
      final up = ResumableUpload(
        transport: google,
        source: BytesUploadSource(bytes(10)),
        session: Uri.parse(session),
        chunkBytes: 262144,
      );
      expect(await up.run(), '1AbCdEfGhIjKlMn');
      expect(google.ranges, ['bytes */10']);
    });

    test(
      '404 / 410 = session gone; 5xx = interrupted; 400 = refused',
      () async {
        for (final (status, type) in [
          (404, isA<UploadSessionGone>()),
          (410, isA<UploadSessionGone>()),
          (503, isA<UploadInterrupted>()),
          (400, isA<UploadRefused>()),
        ]) {
          final google = FakeGoogle(size: 10)..answer = status;
          final up = ResumableUpload(
            transport: google,
            source: BytesUploadSource(bytes(10)),
            session: Uri.parse(session),
            chunkBytes: 262144,
          );
          await expectLater(up.run(from: 0), throwsA(type), reason: '$status');
        }
      },
    );

    test('never sends a byte to a URL that is not Google upload', () async {
      final google = FakeGoogle(size: 10);
      for (final url in [
        'https://evil.example/upload/drive/v3/files',
        'http://www.googleapis.com/upload/drive/v3/files',
        'https://www.googleapis.com/drive/v3/files',
      ]) {
        final up = ResumableUpload(
          transport: google,
          source: BytesUploadSource(bytes(10)),
          session: Uri.parse(url),
          chunkBytes: 262144,
        );
        await expectLater(up.run(from: 0), throwsA(isA<UploadRefused>()));
      }
      expect(google.ranges, isEmpty);
    });

    test('an abort before a piece sends nothing more; an abort while a PUT '
        'is on the wire ends as UploadAborted, not as a drop', () async {
      final google = FakeGoogle(size: 600 * 1024);
      final abort = UploadAbort();
      google.onPut = () {
        if (google.ranges.length == 1) abort.abort();
      };
      final up = ResumableUpload(
        transport: google,
        source: BytesUploadSource(bytes(600 * 1024)),
        session: Uri.parse(session),
        chunkBytes: 262144,
        abort: abort,
      );
      await expectLater(up.run(from: 0), throwsA(isA<UploadAborted>()));
      expect(google.ranges, ['bytes 0-262143/614400']);

      final again = ResumableUpload(
        transport: google,
        source: BytesUploadSource(bytes(10)),
        session: Uri.parse(session),
        chunkBytes: 262144,
        abort: abort,
      );
      await expectLater(again.run(from: 0), throwsA(isA<UploadAborted>()));
      expect(google.ranges, hasLength(1), reason: 'aborted: no byte goes');
    });

    test('Dio transport: an abort cancels the PUT in flight', () async {
      final adapter = _HangingAdapter();
      final t = DioUploadTransport(dio: Dio()..httpClientAdapter = adapter);
      final abort = UploadAbort();
      final up = ResumableUpload(
        transport: t,
        source: BytesUploadSource(bytes(10)),
        session: Uri.parse(session),
        chunkBytes: 262144,
        abort: abort,
      );
      final run = up.run(from: 0);
      await adapter.started.future;
      abort.abort();
      await expectLater(run, throwsA(isA<UploadAborted>()));
      t.close();
    });

    test('Range header reading', () {
      expect(nextByteFrom('bytes=0-262143'), 262144);
      expect(nextByteFrom(null), isNull);
      expect(nextByteFrom('bytes=5-9'), isNull);
    });
  });

  group('holder online (relay status_url)', () {
    test(
      'reads {online}; anything else is unknown; never off a bad link',
      () async {
        final adapter = FakeAdapter()
          ..reply(200, {'online': false})
          ..reply(200, {'online': true})
          ..reply(403, {'detail': 'no'});
        final down = DioFileDownloader(
          allowHttp: false,
          dio: Dio()..httpClientAdapter = adapter,
        );
        final url = Uri.parse('https://relay.zinwe.io/relay/status/f?t=x');
        expect(await down.online(url), isFalse);
        expect(await down.online(url), isTrue);
        expect(await down.online(url), isNull);
        expect(
          await down.online(Uri.parse('http://relay.zinwe.io/relay/status/f')),
          isNull,
        );
        expect(adapter.requests, hasLength(3));
      },
    );
  });

  group('ticket links', () {
    test('https only, http only for a local API, no user info', () {
      expect(
        isFetchableTicketUrl(
          Uri.parse('https://dev.relay.zinwe.io/relay/drive/x?t=1'),
          allowHttp: false,
        ),
        isTrue,
      );
      expect(
        isFetchableTicketUrl(
          Uri.parse('http://10.0.2.2:8100/relay/file/x?t=1'),
          allowHttp: false,
        ),
        isFalse,
      );
      expect(
        isFetchableTicketUrl(
          Uri.parse('http://10.0.2.2:8100/relay/file/x?t=1'),
          allowHttp: true,
        ),
        isTrue,
      );
      expect(
        isFetchableTicketUrl(
          Uri.parse('https://a:b@relay.zinwe.io/x'),
          allowHttp: false,
        ),
        isFalse,
      );
      expect(
        isFetchableTicketUrl(Uri.parse('file:///etc/hosts'), allowHttp: true),
        isFalse,
      );
    });
  });
}

/// An adapter whose answer never comes (a slow line).
final class _HangingAdapter implements HttpClientAdapter {
  final Completer<void> started = Completer<void>();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (!started.isCompleted) started.complete();
    await (cancelFuture ?? Completer<void>().future);
    throw DioException.requestCancelled(
      requestOptions: options,
      reason: 'cancelled',
    );
  }

  @override
  void close({bool force = false}) {}
}

/// Google's resumable endpoint in memory: keeps what it got, answers 308
/// with `Range`, the file JSON at the end; can drop a PUT.
final class FakeGoogle implements UploadTransport {
  FakeGoogle({required this.size});

  final int size;
  final List<String> ranges = [];
  final BytesBuilder _held = BytesBuilder();

  /// PUT numbers (0-based, status checks not counted) whose connection drops
  /// after Google stored nothing.
  Set<int> dropAt = {};

  /// Every byte already arrived before (a status check answers 200).
  bool complete = false;

  /// Answer every PUT with this status instead.
  int? answer;
  int _puts = 0;

  Uint8List get received => _held.toBytes();

  /// Called before each PUT answers (a test can cancel mid-piece here).
  void Function()? onPut;

  @override
  Future<UploadReply> put(
    Uri session,
    Uint8List bytes, {
    required String contentRange,
    UploadAbort? abort,
  }) async {
    ranges.add(contentRange);
    onPut?.call();
    final forced = answer;
    if (forced != null) return UploadReply(forced);
    if (contentRange.startsWith('bytes */')) {
      if (complete || (_held.length == size && size > 0)) {
        return const UploadReply(200, json: {'id': '1AbCdEfGhIjKlMn'});
      }
      return UploadReply(
        308,
        range: _held.length == 0 ? null : 'bytes=0-${_held.length - 1}',
      );
    }
    final n = _puts++;
    if (dropAt.contains(n)) throw StateError('connection reset');
    final m = RegExp(r'^bytes (\d+)-(\d+)/(\d+)$').firstMatch(contentRange)!;
    final from = int.parse(m.group(1)!);
    if (from != _held.length) return const UploadReply(400);
    _held.add(bytes);
    if (_held.length == size) {
      return const UploadReply(201, json: {'id': '1AbCdEfGhIjKlMn'});
    }
    return UploadReply(308, range: 'bytes=0-${_held.length - 1}');
  }
}
