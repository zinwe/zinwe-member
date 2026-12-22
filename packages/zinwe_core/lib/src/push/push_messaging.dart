import 'push_data.dart';

/// The phone's push service (FCM). The app talks to this, never to
/// Firebase, so a build without a Firebase config still runs (live channel
/// only) and tests drive a fake.
abstract interface class PushMessaging {
  /// Starts the service. False when this build has no push (no Firebase
  /// config): nothing else is called then.
  Future<bool> init();

  /// Android 13+ asks to show notifications. True when allowed.
  Future<bool> requestPermission();

  /// This install's FCM token; null when there is none yet. A credential:
  /// never log it.
  Future<String?> token();

  /// A new token (FCM rotates them).
  Stream<String> get tokenRefresh;

  /// A push that arrived while the app was in front.
  Stream<PushData> get foreground;

  /// A system-drawn push the person tapped while the app was running.
  Stream<PushData> get opened;

  /// The system-drawn push that started the app, once.
  Future<PushData?> initial();

  /// Forgets this install's token (sign-out): the next account gets a new
  /// one.
  Future<void> deleteToken();
}

/// No push on this build: the live channel only.
final class NoPushMessaging implements PushMessaging {
  const NoPushMessaging();

  @override
  Future<bool> init() async => false;

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<String?> token() async => null;

  @override
  Stream<String> get tokenRefresh => const Stream.empty();

  @override
  Stream<PushData> get foreground => const Stream.empty();

  @override
  Stream<PushData> get opened => const Stream.empty();

  @override
  Future<PushData?> initial() async => null;

  @override
  Future<void> deleteToken() async {}
}
