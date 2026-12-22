import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'push_background.dart';
import 'push_data.dart';
import 'push_messaging.dart';

/// [PushMessaging] over `firebase_messaging`. Reads the Firebase config
/// the Google services Gradle step puts in the app; without it [init]
/// answers false and the app runs on the live channel alone.
final class FirebasePushMessaging implements PushMessaging {
  FirebasePushMessaging();

  bool _ready = false;

  FirebaseMessaging get _fcm => FirebaseMessaging.instance;

  static Stream<PushData> _data(Stream<RemoteMessage> messages) => messages
      .map((m) => PushData.parse(m.data))
      .where((d) => d != null)
      .cast<PushData>();

  @override
  Future<bool> init() async {
    if (_ready) return true;
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      // Data-only pushes (owner approvals) while the app is not running.
      FirebaseMessaging.onBackgroundMessage(zinweFirebaseBackground);
      _ready = true;
    } on Object catch (e) {
      // No google-services config in this build: no push. Type only.
      debugPrint('zinwe push: off (${e.runtimeType})');
      _ready = false;
    }
    return _ready;
  }

  @override
  Future<bool> requestPermission() async {
    if (!_ready) return false;
    final s = await _fcm.requestPermission();
    return s.authorizationStatus == AuthorizationStatus.authorized ||
        s.authorizationStatus == AuthorizationStatus.provisional;
  }

  // The server sends with the classic FCM registration token (core §5.4,
  // `message.token`). firebase_messaging 17.1 marks the token calls
  // deprecated in favour of register() / onRegistered, which hand out a
  // Firebase Installation ID for direct send instead; moving to that needs
  // a server change first, so the token calls stay.

  @override
  // ignore: deprecated_member_use
  Future<String?> token() async => _ready ? _fcm.getToken() : null;

  @override
  Stream<String> get tokenRefresh =>
      // ignore: deprecated_member_use
      _ready ? _fcm.onTokenRefresh : const Stream.empty();

  @override
  Stream<PushData> get foreground =>
      _ready ? _data(FirebaseMessaging.onMessage) : const Stream.empty();

  @override
  Stream<PushData> get opened => _ready
      ? _data(FirebaseMessaging.onMessageOpenedApp)
      : const Stream.empty();

  @override
  Future<PushData?> initial() async {
    if (!_ready) return null;
    final m = await _fcm.getInitialMessage();
    return m == null ? null : PushData.parse(m.data);
  }

  @override
  Future<void> deleteToken() async {
    // ignore: deprecated_member_use
    if (_ready) await _fcm.deleteToken();
  }
}
