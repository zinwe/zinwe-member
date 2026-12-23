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
  /// F1: the company's file rules (cached for the session).
  Future<FilesInfo> info();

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

final filesRepoProvider = Provider<FilesRepo>(
  (ref) => LiveFilesRepo(
    api: ref.watch(memberChatApiProvider),
    uploads: ref.watch(driveUploadsProvider),
    downloader: ref.watch(fileDownloaderProvider),
    cacheDir: ref.watch(fileCacheDirProvider),
    openFile: ref.watch(openLocalFileProvider),
  ),
);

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

/// Words for a refused register, a ticket or a download.
String fileProblem(Object e, {String kind = 'file'}) {
  if (e is FileRefusal) return e.message;
  if (e is HttpStatusError) {
    final body = e.body;
    final reason = body is Map ? body['reason'] : null;
    if (e.code == 'files_need_pc' && reason is String) {
      final over = body is Map ? body['over_mb'] : null;
      return refusalText(reason, kind: kind, overMb: over is num ? over : null);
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
  });

  final MemberChatApi api;
  final DriveUploads uploads;
  final FileDownloader downloader;
  final Future<Directory> Function() cacheDir;
  final Future<void> Function(String path, String mime) openFile;

  Future<FilesInfo>? _info;
  final Map<String, LinkPreview?> _previews = {};
  final Map<String, DateTime> _previewWait = {};
  final Map<String, Future<String>> _fetching = {};

  @override
  Future<FilesInfo> info() {
    final held = _info;
    if (held != null) return held;
    final f = api.filesInfo();
    _info = f;
    // A failed read is asked again next time.
    unawaited(
      f.then<void>(
        (_) {},
        onError: (Object _) {
          _info = null;
        },
      ),
    );
    return f;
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
      throw FileRefusal(refusalText('rule_pc'));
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
    final held = File(path);
    if (held.existsSync() && held.lengthSync() == file.size) return path;
    if (!file.available) {
      throw const FileRefusal("This file isn't shared any more.", gone: true);
    }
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
    if (wait != null && DateTime.now().isBefore(wait)) return null;
    try {
      final p = await api.linkPreview(url);
      final card = p.title.trim().isEmpty || p.site.trim().isEmpty ? null : p;
      _remember(url, card);
      return card;
    } on HttpStatusError catch (e) {
      if (const {400, 404, 410, 422}.contains(e.statusCode)) {
        _remember(url, null);
      } else {
        _previewWait[url] = DateTime.now().add(const Duration(seconds: 30));
      }
      return null;
    } on Object {
      _previewWait[url] = DateTime.now().add(const Duration(seconds: 30));
      return null;
    }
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
        final copy = File(
          '${dir.path}${Platform.pathSeparator}picked-'
          '${DateTime.now().microsecondsSinceEpoch}-${f.name}',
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

  static Future<PickedFile> _fromX(XFile x) async => PickedFile(
    path: x.path,
    name: x.name,
    size: await x.length(),
    mime: x.mimeType ?? '',
  );
}

/// The sender's first name: the server's `first_name`, else the first word.
String senderFirst(ChatFile f) {
  final s = f.sender;
  if (s == null) return '';
  return s.firstName.isNotEmpty ? s.firstName : s.name.split(' ').first;
}
