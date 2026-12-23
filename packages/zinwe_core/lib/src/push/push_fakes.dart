import 'dart:async';

import '../env/app_kind.dart';
import 'notify_bridge.dart';
import 'push_channels.dart';
import 'push_data.dart';
import 'push_messaging.dart';

/// A [PushMessaging] tests drive: a token, rotations, pushes in front and
/// taps.
final class FakePushMessaging implements PushMessaging {
  FakePushMessaging({
    this.available = true,
    this.allowed = true,
    this.currentToken = 'fcm-1',
    this.initialPush,
  });

  bool available;
  bool allowed;
  String? currentToken;
  PushData? initialPush;
  int permissionAsks = 0;

  /// Token deletes that went through.
  int deletes = 0;

  /// How many next deletes fail (offline).
  int failDeletes = 0;

  final StreamController<String> _refresh = StreamController.broadcast();
  final StreamController<PushData> _front = StreamController.broadcast();
  final StreamController<PushData> _opened = StreamController.broadcast();

  void rotate(String token) {
    currentToken = token;
    _refresh.add(token);
  }

  void arrive(PushData data) => _front.add(data);
  void tap(PushData data) => _opened.add(data);

  @override
  Future<bool> init() async => available;

  @override
  Future<bool> requestPermission() async {
    permissionAsks++;
    return allowed;
  }

  @override
  Future<String?> token() async => currentToken;

  @override
  Stream<String> get tokenRefresh => _refresh.stream;

  @override
  Stream<PushData> get foreground => _front.stream;

  @override
  Stream<PushData> get opened => _opened.stream;

  @override
  Future<PushData?> initial() async {
    final p = initialPush;
    initialPush = null;
    return p;
  }

  @override
  Future<void> deleteToken() async {
    if (failDeletes > 0) {
      failDeletes--;
      throw StateError('offline');
    }
    deletes++;
    // FCM hands out a new token on the next ask, as the real one does.
    currentToken = 'fcm-new-$deletes';
  }
}

/// A [NotifyBridge] that records what would be drawn.
final class FakeNotifyBridge implements NotifyBridge {
  final List<PushChannel> channels = [];
  final List<LocalNotification> shown = [];
  final List<String> cancelled = [];
  LaunchLink? launch;
  int? handle;
  AppKind? app;

  @override
  Future<void> createChannels(List<PushChannel> list) async =>
      channels.addAll(list);

  @override
  Future<void> show(LocalNotification notification) async =>
      shown.add(notification);

  @override
  Future<void> cancel(String tag) async => cancelled.add(tag);

  @override
  Future<LaunchLink?> takeLaunchLink() async {
    final l = launch;
    launch = null;
    return l;
  }

  @override
  Future<void> setBackgroundEntry(int handle, AppKind app) async {
    this.handle = handle;
    this.app = app;
  }
}
