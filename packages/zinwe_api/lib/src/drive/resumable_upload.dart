import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Bytes to upload, read in pieces (a file in the app's private cache).
abstract interface class UploadSource {
  int get length;

  /// [count] bytes from [offset] (fewer only at the end).
  Future<Uint8List> read(int offset, int count);
}

/// An [UploadSource] over a file on this phone.
final class FileUploadSource implements UploadSource {
  FileUploadSource(this.file) : length = file.lengthSync();

  final File file;

  @override
  final int length;

  @override
  Future<Uint8List> read(int offset, int count) async {
    final raf = await file.open();
    try {
      await raf.setPosition(offset);
      return await raf.read(count);
    } finally {
      await raf.close();
    }
  }
}

/// An [UploadSource] over bytes in memory (tests, small files).
final class BytesUploadSource implements UploadSource {
  BytesUploadSource(this.bytes);

  final Uint8List bytes;

  @override
  int get length => bytes.length;

  @override
  Future<Uint8List> read(int offset, int count) async {
    final end = offset + count > bytes.length ? bytes.length : offset + count;
    return Uint8List.sublistView(bytes, offset, end);
  }
}

/// One answer of Google's resumable upload endpoint.
final class UploadReply {
  const UploadReply(this.status, {this.range, this.json});

  final int status;

  /// The `Range` header of a 308 (`bytes=0-1048575`), if any.
  final String? range;

  /// The Drive file JSON of the last PUT (200 / 201).
  final Map<String, Object?>? json;
}

/// Stops an upload in flight: the member cancelled it. [abort] ends the PUT
/// that is on the wire (Dio's cancel token) and no other piece is sent.
final class UploadAbort {
  final Completer<void> _done = Completer<void>();

  bool get aborted => _done.isCompleted;

  /// Completes when [abort] is called.
  Future<void> get whenAborted => _done.future;

  void abort() {
    if (!_done.isCompleted) _done.complete();
  }
}

/// The HTTP side of an upload (v18 §3.6 "Client upload"). The real one is
/// [DioUploadTransport]; tests give a fake that can drop the connection.
abstract interface class UploadTransport {
  /// PUT [bytes] with `Content-Range: bytes a-b/size` (or `bytes */size`
  /// when [bytes] is empty: a status check). [abort] ends the PUT early.
  Future<UploadReply> put(
    Uri session,
    Uint8List bytes, {
    required String contentRange,
    UploadAbort? abort,
  });
}

/// Why an upload stopped.
sealed class DriveUploadError implements Exception {
  const DriveUploadError(this.message);

  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// The connection dropped or Google was busy (5xx, 429): try again later
/// with the same session.
final class UploadInterrupted extends DriveUploadError {
  const UploadInterrupted(super.message);
}

/// The session is gone (404 / 410, or past its hour): ask the server for a
/// new one (`drive/session/`).
final class UploadSessionGone extends DriveUploadError {
  const UploadSessionGone(super.message);
}

/// Google refused the bytes for good (another 4xx), or the session URL is
/// not one of Google's upload URLs.
final class UploadRefused extends DriveUploadError {
  const UploadRefused(super.message);
}

/// The member cancelled ([UploadAbort]): nothing more is sent.
final class UploadAborted extends DriveUploadError {
  const UploadAborted() : super('Cancelled');
}

/// `bytes=0-1048575` → 1048576 (the next byte to send); null when the
/// header is missing or bad (then nothing is held: start from 0).
int? nextByteFrom(String? range) {
  if (range == null) return null;
  final m = RegExp(r'^bytes=0-(\d+)$').firstMatch(range.trim());
  if (m == null) return null;
  final end = int.tryParse(m.group(1)!);
  return end == null ? null : end + 1;
}

/// The Drive file id Google answers (the server checks it again in
/// `drive/done/`).
final RegExp driveFileIdPattern = RegExp(r'^[A-Za-z0-9_-]{10,128}$');

/// Only Google's upload endpoint takes the bytes (v18 §3.6): a session URL
/// anywhere else is refused, so a wrong answer can never send a file to
/// another host.
bool isGoogleUploadUrl(Uri url) =>
    url.scheme == 'https' &&
    url.host == 'www.googleapis.com' &&
    url.path.startsWith('/upload/');

/// Sends one file through a resumable session, from where Google says it
/// stands, in pieces of [chunkBytes] (a multiple of 256 KiB).
final class ResumableUpload {
  ResumableUpload({
    required this.transport,
    required this.source,
    required this.session,
    required this.chunkBytes,
    this.onProgress,
    this.abort,
    bool Function(Uri url)? allowUrl,
  }) : _allow = allowUrl ?? isGoogleUploadUrl;

  final UploadTransport transport;
  final UploadSource source;
  final Uri session;
  final int chunkBytes;

  /// Set when the member cancels: the PUT in flight ends, no next piece.
  final UploadAbort? abort;

  /// Bytes Google holds so far, out of [UploadSource.length].
  final void Function(int sent, int total)? onProgress;
  final bool Function(Uri url) _allow;

  static const int quantum = 256 * 1024;

  /// Asks where the upload stands: the next byte to send, or the Drive file
  /// id when every byte is already there.
  Future<({int next, String? fileId})> status() async {
    _check();
    final reply = await _put(Uint8List(0), 'bytes */${source.length}');
    return _read(reply, 0);
  }

  /// Runs to the end and answers the Drive file id. [from] skips the status
  /// check (a fresh session starts at 0).
  Future<String> run({int? from}) async {
    _check();
    int next;
    if (from != null) {
      next = from;
    } else {
      final s = await status();
      final id = s.fileId;
      if (id != null) return id;
      next = s.next;
    }
    final size = source.length;
    final step = chunkBytes < quantum
        ? quantum
        : chunkBytes - chunkBytes % quantum;
    if (size == 0) {
      final reply = await _put(Uint8List(0), 'bytes */0');
      final r = _read(reply, 0);
      final id = r.fileId;
      if (id != null) return id;
      throw const UploadInterrupted('No file id for an empty file');
    }
    while (true) {
      onProgress?.call(next, size);
      final count = size - next < step ? size - next : step;
      final bytes = await source.read(next, count);
      if (bytes.length != count) {
        throw const UploadRefused('The file changed on this phone');
      }
      final reply = await _put(bytes, 'bytes $next-${next + count - 1}/$size');
      final r = _read(reply, next);
      final id = r.fileId;
      if (id != null) {
        onProgress?.call(size, size);
        return id;
      }
      next = r.next;
    }
  }

  void _check() {
    if (!_allow(session)) {
      throw const UploadRefused('Not a Google upload URL');
    }
  }

  Future<UploadReply> _put(Uint8List bytes, String range) async {
    if (abort?.aborted ?? false) throw const UploadAborted();
    try {
      final reply = await transport.put(
        session,
        bytes,
        contentRange: range,
        abort: abort,
      );
      if (abort?.aborted ?? false) throw const UploadAborted();
      return reply;
    } on DriveUploadError {
      rethrow;
    } on Object catch (e) {
      if (abort?.aborted ?? false) throw const UploadAborted();
      throw UploadInterrupted(e.runtimeType.toString());
    }
  }

  ({int next, String? fileId}) _read(UploadReply reply, int sentFrom) {
    final status = reply.status;
    if (status == 200 || status == 201) {
      final id = reply.json?['id'];
      if (id is String && driveFileIdPattern.hasMatch(id)) {
        return (next: source.length, fileId: id);
      }
      throw const UploadRefused('Google answered without a file id');
    }
    if (status == 308) {
      return (next: nextByteFrom(reply.range) ?? 0, fileId: null);
    }
    if (status == 404 || status == 410) {
      throw UploadSessionGone('Google answered $status');
    }
    if (status == 408 || status == 429 || status >= 500) {
      throw UploadInterrupted('Google answered $status');
    }
    throw UploadRefused('Google answered $status');
  }
}

/// [UploadTransport] on its own [Dio]: no Zinwe headers, no token, no
/// logging (the session URL is a credential for one upload).
final class DioUploadTransport implements UploadTransport {
  DioUploadTransport({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 20),
              sendTimeout: const Duration(minutes: 2),
              receiveTimeout: const Duration(minutes: 2),
            ),
          );

  final Dio _dio;

  @override
  Future<UploadReply> put(
    Uri session,
    Uint8List bytes, {
    required String contentRange,
    UploadAbort? abort,
  }) async {
    final cancel = CancelToken();
    if (abort != null) {
      unawaited(abort.whenAborted.then((_) => cancel.cancel('cancelled')));
    }
    final res = await _dio.putUri<Object?>(
      session,
      cancelToken: cancel,
      data: Stream<List<int>>.value(bytes),
      options: Options(
        headers: {
          Headers.contentLengthHeader: bytes.length,
          'Content-Range': contentRange,
        },
        followRedirects: false,
        responseType: ResponseType.json,
        validateStatus: (_) => true,
      ),
    );
    final data = res.data;
    return UploadReply(
      res.statusCode ?? 0,
      range: res.headers.value('range'),
      json: data is Map<String, Object?> ? data : null,
    );
  }

  void close() => _dio.close(force: true);
}
