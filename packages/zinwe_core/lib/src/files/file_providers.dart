import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:zinwe_api/zinwe_api.dart';

import '../device/device_identity.dart';
import '../env/app_kind.dart';
import '../providers.dart';
import '../session/session_controller.dart';
import '../session/session_state.dart';
import '../store/store_runtime.dart';
import 'drive_uploads.dart';

/// The app's cache folder (uploads waiting for Drive, files opened from a
/// ticket). Tests override it with a temp folder.
final fileCacheDirProvider = Provider<Future<Directory> Function()>(
  (ref) => getApplicationCacheDirectory,
);

/// PUTs bytes to a Google resumable session: its own client, no Zinwe
/// headers, no token.
final uploadTransportProvider = Provider<UploadTransport>((ref) {
  final t = DioUploadTransport();
  ref.onDispose(t.close);
  return t;
});

/// Fetches ticket links (F4) into the cache. `http` only when the API
/// itself is `http` (a local backend in the dev flavour).
final fileDownloaderProvider = Provider<FileDownloader>((ref) {
  final api = ref.watch(appEnvironmentProvider).apiBaseUrl;
  return DioFileDownloader(allowHttp: api.scheme == 'http');
});

/// The server's upload routes for this app.
final driveRoutesProvider = Provider<DriveRoutes>((ref) {
  return switch (ref.watch(appEnvironmentProvider).kind) {
    AppKind.member => MemberDriveRoutes(ref.watch(memberChatApiProvider)),
    // Zinwe Business brings the owner routes with MB26.
    AppKind.business => const _NoDriveRoutes(),
  };
});

/// Where a ready upload goes: a chat line through the outbox (so it shows
/// at once and survives a kill), or a task attach (tasks T4).
final uploadDeliveryProvider = Provider<UploadDelivery>((ref) {
  return (job, file) async {
    final conv = job.convKey;
    if (conv != null) {
      final outbox = ref.read(outboxProvider);
      if (outbox == null) throw StateError('The store is not open');
      await outbox.sendLine(
        conv,
        job.body,
        fileId: file.id,
        fileShown: shownFileJson(file),
      );
      return;
    }
    final task = job.target;
    if (task.kind == 'task' && task.id != null) {
      await ref.read(tasksApiProvider).attach(task.id!, fileId: file.id);
      return;
    }
    // A file for a task still being made is attached by its create call
    // (`attachment_refs`); nothing more to send.
  };
});

/// Where an app keeps its upload jobs (also wiped by the session at
/// sign-out, even when [driveUploadsProvider] was never made).
String driveUploadsKey(AppKind kind) => 'zinwe.${kind.apiName}.drive_uploads';

/// Files on their way to the company's Drive (MB11, BE-05). Resumed when
/// the session is signed in, when the network comes back, when the app
/// comes to the foreground ([UploadsLifecycle]) and on their own with a
/// back-off; every job and cached copy is wiped at sign-out.
final driveUploadsProvider = Provider<DriveUploads>((ref) {
  final kind = ref.watch(appEnvironmentProvider).kind;
  bool signedIn() =>
      ref.read(sessionControllerProvider).value is SessionSignedIn;
  final uploads = DriveUploads(
    routes: ref.watch(driveRoutesProvider),
    transport: ref.watch(uploadTransportProvider),
    store: ref.watch(keyValueStoreProvider),
    storeKey: driveUploadsKey(kind),
    cacheDir: ref.watch(fileCacheDirProvider),
    deliver: (job, file) => ref.read(uploadDeliveryProvider)(job, file),
    mayRetry: signedIn,
  );
  final network = ref.watch(networkChangesProvider).listen((results) {
    final online = results.any((r) => r != ConnectivityResult.none);
    if (online && signedIn()) unawaited(uploads.resumeAll());
  });
  ref
    ..onDispose(uploads.dispose)
    ..onDispose(network.cancel)
    ..listen(sessionControllerProvider, (before, now) {
      final was = before?.value;
      final value = now.value;
      if (value is SessionSignedIn && was is! SessionSignedIn) {
        unawaited(uploads.resumeAll());
      }
      if (value is SessionSignedOut && was is SessionSignedIn) {
        unawaited(uploads.clearAll());
        unawaited(clearOpenedFiles(ref.read(fileCacheDirProvider)));
      }
    }, fireImmediately: true);
  return uploads;
});

/// The jobs, for screens.
final driveUploadJobsProvider = StreamProvider<List<UploadJob>>((ref) {
  final uploads = ref.watch(driveUploadsProvider);
  final out = StreamController<List<UploadJob>>();
  out.add(uploads.jobs);
  final sub = uploads.changes.listen(out.add);
  ref.onDispose(() async {
    await sub.cancel();
    await out.close();
  });
  return out.stream;
});

/// Keeps [driveUploadsProvider] alive from the app's start, so waiting
/// uploads resume when the app opens (not only once a chat or task screen
/// is shown), and resumes them when the app comes back to the foreground.
/// Put it once above the app's router (the member app).
class UploadsLifecycle extends ConsumerStatefulWidget {
  const UploadsLifecycle({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<UploadsLifecycle> createState() => _UploadsLifecycleState();
}

class _UploadsLifecycleState extends ConsumerState<UploadsLifecycle> {
  late final AppLifecycleListener _listener;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(onResume: _resume);
  }

  void _resume() {
    if (ref.read(sessionControllerProvider).value is! SessionSignedIn) return;
    unawaited(ref.read(driveUploadsProvider).resumeAll());
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(driveUploadsProvider);
    return widget.child;
  }
}

/// Files opened from a ticket are kept in `opened/` until sign-out.
Future<Directory> openedFilesDir(Future<Directory> Function() cache) async {
  final base = await cache();
  final dir = Directory('${base.path}${Platform.pathSeparator}opened');
  if (!dir.existsSync()) await dir.create(recursive: true);
  return dir;
}

/// Deletes every opened file (sign-out).
Future<void> clearOpenedFiles(Future<Directory> Function() cache) async {
  try {
    final base = await cache();
    final dir = Directory('${base.path}${Platform.pathSeparator}opened');
    if (dir.existsSync()) await dir.delete(recursive: true);
  } on Object {
    // Nothing to clean.
  }
}

final class _NoDriveRoutes implements DriveRoutes {
  const _NoDriveRoutes();

  Never _no() => throw UnsupportedError('No upload routes in this app yet');

  @override
  Future<RegisteredFile> register({
    required String name,
    required int size,
    required FileTarget target,
    String mime = '',
    num? durationS,
    bool voiceNote = false,
  }) async => _no();

  @override
  Future<FileUpload> session(String fileId) async => _no();

  @override
  Future<ChatFile> done(String fileId, String driveFileId) async => _no();

  @override
  Future<void> failed(String fileId, String reason) async => _no();
}
