import 'dart:async';

import 'package:dio/dio.dart';

/// The relay or Drive link of a file ticket refused (bad link, 4xx/5xx).
final class FileDownloadError implements Exception {
  const FileDownloadError(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  /// 410: the sender stopped sharing it, or it isn't in Drive any more.
  bool get gone => statusCode == 410;

  @override
  String toString() => 'FileDownloadError($message)';
}

/// Fetches a file ticket's URL (F4 `url`) into a file on this phone. The
/// ticket rides in the URL, so it goes on its own [Dio]: no Zinwe headers,
/// no token, nothing logged.
abstract interface class FileDownloader {
  Future<void> download(
    Uri url,
    String savePath, {
    void Function(int received, int total)? onProgress,
  });
}

/// A ticket link the phone may fetch: `https`, or `http` only when the API
/// itself runs on `http` (a local backend in the dev flavour).
bool isFetchableTicketUrl(Uri url, {required bool allowHttp}) =>
    url.hasAuthority &&
    url.userInfo.isEmpty &&
    (url.scheme == 'https' || (allowHttp && url.scheme == 'http'));

final class DioFileDownloader implements FileDownloader {
  DioFileDownloader({required this.allowHttp, Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 20),
              receiveTimeout: const Duration(minutes: 5),
            ),
          );

  final bool allowHttp;
  final Dio _dio;

  @override
  Future<void> download(
    Uri url,
    String savePath, {
    void Function(int received, int total)? onProgress,
  }) async {
    if (!isFetchableTicketUrl(url, allowHttp: allowHttp)) {
      throw const FileDownloadError('Not a file link this app opens');
    }
    try {
      final res = await _dio.downloadUri(
        url,
        savePath,
        onReceiveProgress: onProgress,
        options: Options(
          followRedirects: false,
          validateStatus: (s) => s != null && s >= 200 && s < 300,
        ),
      );
      if ((res.statusCode ?? 0) >= 300) {
        throw FileDownloadError(
          'HTTP ${res.statusCode}',
          statusCode: res.statusCode,
        );
      }
    } on DioException catch (e) {
      throw FileDownloadError(e.type.name, statusCode: e.response?.statusCode);
    }
  }

  void close() => _dio.close(force: true);
}
