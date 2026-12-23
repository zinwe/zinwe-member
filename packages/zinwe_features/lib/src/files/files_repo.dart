import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:open_filex/open_filex.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_core/zinwe_core.dart';

import '../chat/classify.dart' show mayPreview;

/// A file picked on this phone (camera, the system photo picker, Files).
@immutable
final class PickedFile {
  const PickedFile({
    required this.path,
    required this.name,
    required this.size,
    this.mime = '',
  });

  final String path;
  final String name;
  final int size;
  final String mime;
}

/// The three ways to pick (MB11): the camera intent, the system photo
/// picker (no storage permission), and the Files picker. Tests give a fake.
abstract interface class FilePicking {
  Future<List<PickedFile>> camera();
  Future<List<PickedFile>> gallery();
  Future<List<PickedFile>> files();

  /// Sign-out: the pickers' own cache copies go.
  Future<void> clearCache();
}

/// Why a file can't be sent or opened, in words for the screen.
final class FileRefusal implements Exception {
  const FileRefusal(this.message, {this.gone = false});

  final String message;

  /// The file isn't shared any more (410).
  final bool gone;

  @override
  String toString() => 'FileRefusal($message)';
}

/// What the chat and task screens do with files (MB11, MB10b). The app
/// gets [LiveFilesRepo]; tests give a fake.
abstract interface class FilesRepo {
  /// F1: the company's file rules (kept for [LiveFilesRepo.infoFor], and
  /// read again after a `drive.changed`, a sign-in or a foreground).
  Future<FilesInfo> info();

  /// The rules changed (Drive connected or not): the next [info] asks.
  void forgetInfo();

  /// Files on their way to Drive.
  Stream<List<UploadJob>> watchUploads();

  /// Checks the company's rules, then starts the upload (BE-05). Throws
  /// [FileRefusal] with the server's words when it can't go.
  Future<void> upload(
    PickedFile file, {
    required FileTarget target,
    String? convKey,
    String body = '',
    bool privateTask = false,
  });

  Future<void> retryUpload(String jobId);
  Future<void> cancelUpload(String jobId);

  /// F9: Drive files this member may open (`/drive` in the composer).
  Future<List<FileSearchHit>> search(String q, {String? kind});

  /// F4 + the ticket link: the file in the app's cache, ready to open.
  /// Throws [FileRefusal].
  Future<String> fetch(ChatFile file, {void Function(double)? onProgress});

  /// Opens a fetched file in another app (open_filex).
  Future<void> openLocal(String path, {String mime = ''});

  /// Is the PC holding [file] on now? Null when unknown.
  Future<bool?> holderOnline(ChatFile file);

  /// C43 link card; null = no card. Never asked for a private host.
  Future<LinkPreview?> preview(String url);
}

/// How this member's phone may send files (`GET /api/member/me/`
/// `files_send`); the app overrides it from its `me` read.
final filesSendProvider = Provider<FilesSend>((ref) => FilesSend.none);

/// The company's name for "Photos and files you send go to {Company}'s
/// Google Drive"; the app overrides it.
final companyNameProvider = Provider<String>((ref) => '');

/// The pickers; tests override it.
final filePickingProvider = Provider<FilePicking>(
  (ref) => DeviceFilePicking(ref.watch(fileCacheDirProvider)),
);

/// Opens a fetched file in another app; tests override it.
final openLocalFileProvider =
    Provider<Future<void> Function(String path, String mime)>(
      (ref) => (path, mime) async {
        final r = await OpenFilex.open(path, type: mime.isEmpty ? null : mime);
        if (r.type != ResultType.done) {
          throw const FileRefusal('No app on this phone opens this file.');
        }
      },
    );

/// The file routes for this app: the member's in the member app. Zinwe
/// Business gets [NoFilesRepo] until MB26 brings the owner routes, so an
/// owner token never reaches `/api/member/` (a 401 there could end the
/// owner's session).
final filesRepoProvider = Provider<FilesRepo>((ref) {
  switch (ref.watch(appEnvironmentProvider).kind) {
    case AppKind.business:
      return const NoFilesRepo();
    case AppKind.member:
      break;
  }
  final repo = LiveFilesRepo(
    api: ref.watch(memberChatApiProvider),
    uploads: ref.watch(driveUploadsProvider),
    downloader: ref.watch(fileDownloaderProvider),
    cacheDir: ref.watch(fileCacheDirProvider),
    openFile: ref.watch(openLocalFileProvider),
  );
  ref.listen(sessionControllerProvider, (before, now) {
    final was = before?.value;
    final value = now.value;
    if (value is SessionSignedIn && was is! SessionSignedIn) repo.forgetInfo();
    if (value is SessionSignedOut && was is SessionSignedIn) {
      unawaited(_quietly(ref.read(filePickingProvider).clearCache));
    }
  });
  // v18 §3.10: Drive connected, disconnected or broken; and a resume, when
  // the live channel replays what was missed.
  ref.listen(liveNotesProvider, (_, next) {
    final note = next.value;
    if (note is EventNote && note.event.type == 'drive.changed') {
      repo.forgetInfo();
    } else if (note is SyncedNote) {
      repo.forgetInfo();
    }
  });
  return repo;
});

Future<void> _quietly(Future<void> Function() f) async {
  try {
    await f();
  } on Object {
    // Best effort.
  }
}

/// Bytes in the words the boards use: "18 MB", "2.4 MB", "512 KB".
String fileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
  final mb = bytes / (1024 * 1024);
  if (mb < 10) {
    final one = (mb * 10).round() / 10;
    return '${one == one.roundToDouble() ? one.toInt() : one} MB';
  }
  if (mb < 1024) return '${mb.round()} MB';
  final gb = (mb / 1024 * 10).round() / 10;
  return '${gb == gb.roundToDouble() ? gb.toInt() : gb} GB';
}

/// The line under a file's name: its size and where it opens from
/// ("2.4 MB · on Google Drive", "Opens while Asha's PC is on").
String fileWhere(ChatFile f, {String? who}) {
  final parts = <String>[fileSize(f.size), ?who];
  if (f.onDrive) {
    parts.add(switch (f.drive?.state) {
      'uploading' => 'uploading to Google Drive',
      'failed' || 'missing' => 'not in Google Drive',
      _ => 'on Google Drive',
    });
  } else if (f.mine) {
    parts.add('on your PC');
  } else {
    final first = senderFirst(f);
    parts.add(
      first.isEmpty
          ? 'opens while their PC is on'
          : "opens while $first's PC is on",
    );
  }
  final out = parts.join(' · ');
  return out[0].toUpperCase() + out.substring(1);
}

/// Words for a refused register, a ticket or a download. The server's
/// words win (v18 §3.6); [refusalText] only fills in when it sent none.
String fileProblem(Object e, {String kind = 'file'}) {
  if (e is FileRefusal) return e.message;
  if (e is HttpStatusError) {
    final body = e.body;
    final reason = body is Map ? body['reason'] : null;
    if (e.code == 'files_need_pc') {
      final said = e.detail;
      if (said != null && said.isNotEmpty) return said;
      return refusalText(reason is String ? reason : 'no_drive', kind: kind);
    }
    if (e.statusCode == 410) return "This file isn't shared any more.";
    final detail = e.detail;
    if (detail != null && detail.isNotEmpty) return detail;
    return "Couldn't do that. Try again.";
  }
  if (e is NetworkError) return "You're offline. Try again when you're back.";
  return "Couldn't do that. Try again.";
}

/// [FilesRepo] over the member routes, [DriveUploads] and the ticket
/// downloader.
final class LiveFilesRepo implements FilesRepo {
  LiveFilesRepo({
    required this.api,
    required this.uploads,
    required this.downloader,
    required this.cacheDir,
    required this.openFile,
    this.infoFor = const Duration(minutes: 5),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final MemberChatApi api;
  final DriveUploads uploads;
  final FileDownloader downloader;
  final Future<Directory> Function() cacheDir;
  final Future<void> Function(String path, String mime) openFile;

  /// How long the F1 rules are kept before they are read again.
  final Duration infoFor;
  final DateTime Function() _now;

  Future<FilesInfo>? _info;
  DateTime? _infoAt;
  final Map<String, LinkPreview?> _previews = {};
  final Map<String, DateTime> _previewWait = {};
  final Map<String, Future<String>> _fetching = {};

  @override
  Future<FilesInfo> info() {
    final held = _info;
    final at = _infoAt;
    if (held != null && at != null && _now().difference(at) < infoFor) {
      return held;
    }
    final f = api.filesInfo();
    _info = f;
    _infoAt = _now();
    // A failed read is asked again next time.
    unawaited(
      f.then<void>(
        (_) {},
        onError: (Object _) {
          if (identical(_info, f)) forgetInfo();
        },
      ),
    );
    return f;
  }

  @override
  void forgetInfo() {
    _info = null;
    _infoAt = null;
  }

  @override
  Stream<List<UploadJob>> watchUploads() async* {
    yield uploads.jobs;
    yield* uploads.changes;
  }

  @override
  Future<void> upload(
    PickedFile file, {
    required FileTarget target,
    String? convKey,
    String body = '',
    bool privateTask = false,
  }) async {
    final kind = fileKindOf(file.name, file.mime);
    final FilesInfo rules;
    try {
      rules = await info();
    } on Object catch (e) {
      throw FileRefusal(fileProblem(e, kind: kind));
    }
    if (!rules.allowed) {
      throw FileRefusal(refusalText('no_drive'));
    }
    // A task takes pictures, documents and files only, and no risky name
    // (task_service FILE_KINDS): refused here, before any copy or register.
    if ((target.kind == 'task' || target.kind == 'new_task') &&
        !taskTakesFile(file.name, file.mime)) {
      throw const FileRefusal(taskFileRefused);
    }
    if (rules.maxBytes > 0 && file.size > rules.maxBytes) {
      throw FileRefusal(
        'Files over ${fileSize(rules.maxBytes)} are sent from a PC.',
      );
    }
    final decision = decideStore(
      rules: rules.drive,
      kind: kind,
      size: file.size,
      target: target,
      privateTask: privateTask,
    );
    if (decision.refused) throw FileRefusal(decision.detail);
    try {
      await uploads.start(
        source: File(file.path),
        name: file.name,
        mime: file.mime,
        target: target,
        convKey: convKey,
        body: body,
      );
    } on Object catch (e) {
      throw FileRefusal(fileProblem(e, kind: kind));
    } finally {
      // The queue sends its own copy: the picker's copy in our cache goes
      // now (never a file outside the app's cache).
      await _dropPicked(file.path);
    }
  }

  Future<void> _dropPicked(String path) async {
    try {
      if (!isInCache(path, await cacheDir())) return;
      final f = File(path);
      if (f.existsSync()) await f.delete();
    } on Object {
      // Gone already; the sign-out wipe catches the rest.
    }
  }

  @override
  Future<void> retryUpload(String jobId) => uploads.retry(jobId);

  @override
  Future<void> cancelUpload(String jobId) => uploads.cancel(jobId);

  @override
  Future<List<FileSearchHit>> search(String q, {String? kind}) =>
      api.searchFiles(q: q.trim(), kind: kind, limit: 20);

  @override
  Future<String> fetch(ChatFile file, {void Function(double)? onProgress}) {
    final busy = _fetching[file.id];
    if (busy != null) return busy;
    final f = _fetch(file, onProgress).whenComplete(() {
      _fetching.remove(file.id);
    });
    _fetching[file.id] = f;
    return f;
  }

  Future<String> _fetch(
    ChatFile file,
    void Function(double)? onProgress,
  ) async {
    final dir = await openedFilesDir(cacheDir);
    final safe = file.name.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), '_');
    final id = file.id.replaceAll(RegExp(r'[^A-Za-z0-9-]'), '');
    final path = '${dir.path}${Platform.pathSeparator}$id-$safe';
    // A stopped file never opens, not even from a copy opened before.
    if (!file.available || file.expired) {
      _deleteQuietly(path);
      throw const FileRefusal("This file isn't shared any more.", gone: true);
    }
    final held = File(path);
    if (held.existsSync() && held.lengthSync() == file.size) return path;
    final FileTicket ticket;
    try {
      ticket = await api.fileTicket(file.id);
    } on HttpStatusError catch (e) {
      if (e.statusCode == 410) {
        throw const FileRefusal("This file isn't shared any more.", gone: true);
      }
      if (e.code == 'drive_not_ready') {
        throw const FileRefusal('This file is still on its way to Drive.');
      }
      throw FileRefusal(fileProblem(e));
    } on ApiError catch (e) {
      throw FileRefusal(fileProblem(e));
    }
    final part = '$path.part';
    try {
      await downloader.download(
        Uri.parse(ticket.url),
        part,
        onProgress: onProgress == null
            ? null
            : (got, total) {
                final all = total > 0 ? total : file.size;
                if (all > 0) onProgress((got / all).clamp(0, 1));
              },
      );
      await File(part).rename(path);
      return path;
    } on FileDownloadError catch (e) {
      _deleteQuietly(part);
      if (e.gone) {
        throw const FileRefusal("This file isn't shared any more.", gone: true);
      }
      if (!file.onDrive) {
        final first = senderFirst(file);
        throw FileRefusal(
          first.isEmpty
              ? 'The PC that has this file is off. It opens when it is on '
                    'again.'
              : "$first's PC is off. This opens when it is on again.",
        );
      }
      throw const FileRefusal("Couldn't open this file. Try again.");
    } on Object {
      _deleteQuietly(part);
      throw const FileRefusal("Couldn't open this file. Try again.");
    }
  }

  static void _deleteQuietly(String path) {
    try {
      final f = File(path);
      if (f.existsSync()) f.deleteSync();
    } on Object {
      // Gone already.
    }
  }

  @override
  Future<void> openLocal(String path, {String mime = ''}) =>
      openFile(path, mime);

  @override
  Future<bool?> holderOnline(ChatFile file) async {
    if (file.onDrive && file.drive?.state == 'ready') return true;
    try {
      final t = await api.fileTicket(file.id);
      final status = t.statusUrl;
      if (status == null) return null;
      return await downloader.online(Uri.parse(status));
    } on Object {
      return null;
    }
  }

  @override
  Future<LinkPreview?> preview(String url) async {
    if (!mayPreview(url)) return null;
    if (_previews.containsKey(url)) return _previews[url];
    final wait = _previewWait[url];
    if (wait != null && _now().isBefore(wait)) return null;
    try {
      final p = await api.linkPreview(url);
      final card = p.title.trim().isEmpty || p.site.trim().isEmpty ? null : p;
      _remember(url, card);
      return card;
    } on HttpStatusError catch (e) {
      if (const {400, 404, 410, 422}.contains(e.statusCode)) {
        _remember(url, null);
      } else {
        _askLater(url, e.retryAfter);
      }
      return null;
    } on ThrottledError catch (e) {
      _askLater(url, e.retryAfter);
      return null;
    } on Object {
      _askLater(url, null);
      return null;
    }
  }

  /// C43: 429 / 5xx = ask later, after the server's Retry-After when it
  /// sent one (30 s otherwise, at most 10 min).
  void _askLater(String url, Duration? retryAfter) {
    var wait = retryAfter ?? const Duration(seconds: 30);
    if (wait <= Duration.zero) wait = const Duration(seconds: 30);
    if (wait > const Duration(minutes: 10)) wait = const Duration(minutes: 10);
    _previewWait[url] = _now().add(wait);
  }

  void _remember(String url, LinkPreview? card) {
    if (_previews.length >= 300) _previews.remove(_previews.keys.first);
    _previews[url] = card;
    _previewWait.remove(url);
  }
}

/// The real pickers. Camera: the camera app's intent (no camera
/// permission in this app). Gallery: the system photo picker (no storage
/// permission). Files: the system file picker.
final class DeviceFilePicking implements FilePicking {
  DeviceFilePicking(this.cacheDir);

  final Future<Directory> Function() cacheDir;
  final ImagePicker _images = ImagePicker();

  @override
  Future<List<PickedFile>> camera() async {
    final x = await _images.pickImage(source: ImageSource.camera);
    return x == null ? const [] : [await _fromX(x)];
  }

  @override
  Future<List<PickedFile>> gallery() async {
    final list = await _images.pickMultipleMedia(limit: 10);
    return [for (final x in list) await _fromX(x)];
  }

  @override
  Future<List<PickedFile>> files() async {
    final picked = await FilePicker.pickFiles();
    final out = <PickedFile>[];
    for (final f in picked) {
      var path = f.path;
      if (path == null) {
        // A content link only: copy it into the cache first.
        final dir = await cacheDir();
        final safe = f.name.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), '_');
        final copy = File(
          '${dir.path}${Platform.pathSeparator}picked-'
          '${DateTime.now().microsecondsSinceEpoch}-$safe',
        );
        final sink = copy.openWrite();
        try {
          await sink.addStream(f.readAsByteStream());
        } finally {
          await sink.close();
        }
        path = copy.path;
      }
      out.add(
        PickedFile(
          path: path,
          name: f.name,
          size: await f.length() ?? File(path).lengthSync(),
          mime: f.xFile.mimeType ?? '',
        ),
      );
    }
    return out;
  }

  @override
  Future<void> clearCache() async {
    await FilePicker.clearTemporaryFiles();
    await wipeFileCache(cacheDir);
  }

  static Future<PickedFile> _fromX(XFile x) async => PickedFile(
    path: x.path,
    name: x.name,
    size: await x.length(),
    mime: x.mimeType ?? '',
  );
}

/// [FilesRepo] for an app with no file routes yet (Zinwe Business until
/// MB26): nothing is asked of the server, every action says so.
final class NoFilesRepo implements FilesRepo {
  const NoFilesRepo();

  static const FileRefusal _no = FileRefusal(
    'Files come to this app in a later version.',
  );

  @override
  Future<FilesInfo> info() async => const FilesInfo();

  @override
  void forgetInfo() {}

  @override
  Stream<List<UploadJob>> watchUploads() => Stream.value(const []);

  @override
  Future<void> upload(
    PickedFile file, {
    required FileTarget target,
    String? convKey,
    String body = '',
    bool privateTask = false,
  }) async => throw _no;

  @override
  Future<void> retryUpload(String jobId) async {}

  @override
  Future<void> cancelUpload(String jobId) async {}

  @override
  Future<List<FileSearchHit>> search(String q, {String? kind}) async =>
      throw _no;

  @override
  Future<String> fetch(
    ChatFile file, {
    void Function(double)? onProgress,
  }) async => throw _no;

  @override
  Future<void> openLocal(String path, {String mime = ''}) async => throw _no;

  @override
  Future<bool?> holderOnline(ChatFile file) async => null;

  @override
  Future<LinkPreview?> preview(String url) async => null;
}

/// The sender's first name: the server's `first_name`, else the first word.
String senderFirst(ChatFile f) {
  final s = f.sender;
  if (s == null) return '';
  return s.firstName.isNotEmpty ? s.firstName : s.name.split(' ').first;
}
