import 'dart:async';
import 'dart:ui' show DartPluginRegistrant;

import 'package:firebase_messaging/firebase_messaging.dart' show RemoteMessage;
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show WidgetsFlutterBinding;
import 'package:zinwe_api/zinwe_api.dart';

import '../env/app_environment.dart';
import '../storage/token_store.dart';
import 'notify_bridge.dart';
import 'push_data.dart';
import 'push_guard.dart';

/// What the lock screen says for each kind (visibility private, §3.1).
String publicTitleFor(String kind) => switch (kind) {
  'task' => 'Task updated',
  'approval' => 'New request',
  'alert' => 'New alert',
  _ => 'New message',
};

/// The notification a data-only push draws. Null when the push carries no
/// title (a data-only message must always end in a shown notification, so
/// the server always sends one, core §5.5).
LocalNotification? notificationFor(PushData data) {
  final title = data.title;
  if (title == null) return null;
  return LocalNotification(
    tag: data.id ?? data.kind,
    channel: data.channel ?? data.kind,
    kind: data.kind,
    title: title,
    body: data.body,
    link: data.link,
    approval: data.approval != null && data.approval!.answerable
        ? data.approval
        : null,
    publicTitle: publicTitleFor(data.kind),
  );
}

/// What a data-only push becomes when nobody here may read it (signed out,
/// or for another account): no names, no actions, no link (a1c #13).
LocalNotification hiddenNotificationFor(PushData data) => LocalNotification(
  tag: data.id ?? data.kind,
  channel: data.channel ?? data.kind,
  kind: data.kind,
  title: publicTitleFor(data.kind),
  body: 'Sign in to see this.',
  publicTitle: publicTitleFor(data.kind),
);

/// Draws a data-only push. Notification-form pushes are drawn by Android.
/// Its text and actions are drawn only when [audience] may see it; with no
/// audience (the subject names no app) it is drawn hidden.
Future<void> showDataOnly(
  PushData data,
  NotifyBridge bridge, {
  required PushAudience? audience,
}) async {
  if (!data.dataOnly) return;
  final open = audience != null && await audience.sees(data);
  final n = open ? notificationFor(data) : hiddenNotificationFor(data);
  if (n != null) await bridge.show(n);
}

/// FCM's background handler (its own isolate, app not in front).
@pragma('vm:entry-point')
Future<void> zinweFirebaseBackground(RemoteMessage message) async {
  // Secure storage is read below: its plugin must be registered here.
  DartPluginRegistrant.ensureInitialized();
  final data = PushData.parse(message.data);
  if (data == null) return;
  await showDataOnly(
    data,
    const MethodChannelNotifyBridge(),
    audience: PushAudience.forSubject(data.subject),
  );
}

/// How an Approve / Decline tap ended.
enum ApprovalResult {
  approved,
  declined,
  alreadyAnswered,
  signedOut,
  failed,

  /// Tapped on a locked phone: nothing was sent (§3.1, a1c #12).
  locked,
}

/// Sends the owner's answer and replaces the notification with what
/// happened (core §5.5, BIZ-04). Never retries: a second tap of a lost
/// answer is safe (`only_if_pending`), and the app is one tap away.
final class ApprovalDecider {
  const ApprovalDecider({required this.api, required this.bridge});

  final OwnerApprovalsApi api;
  final NotifyBridge bridge;

  Future<ApprovalResult> answer(ApprovalTap tap) async {
    if (tap.locked) {
      // The owner token is never used from a locked phone. The ask is drawn
      // again, with its buttons when its type takes them, so the owner can
      // answer once unlocked.
      final type = tap.type;
      await bridge.show(
        LocalNotification(
          tag: tap.tag,
          channel: 'approval',
          kind: 'approval',
          title: tap.title ?? 'New request',
          body: 'Unlock your phone to answer.',
          link: tap.link,
          approval: type == null
              ? null
              : ApprovalAsk(
                  type: type,
                  workLogId: tap.workLogId,
                  actions: const ['approve', 'decline'],
                ),
          publicTitle: publicTitleFor('approval'),
        ),
      );
      return ApprovalResult.locked;
    }
    ApprovalResult result;
    String title;
    String? body;
    try {
      final d = await api.decide(tap.workLogId, approve: tap.approve);
      switch (d.outcome) {
        case ApprovalOutcome.saved:
          final approved = d.approval.isEmpty
              ? tap.approve
              : d.approval == 'approved';
          result = approved ? ApprovalResult.approved : ApprovalResult.declined;
          title = approved ? 'Approved' : 'Declined';
          body = tap.title;
        case ApprovalOutcome.alreadyDecided:
          result = ApprovalResult.alreadyAnswered;
          title = switch (d.approval) {
            'approved' => 'Already approved',
            'denied' => 'Already declined',
            _ => 'Already answered',
          };
          body = 'This ask was answered before. Nothing changed.';
      }
    } on UnauthorizedError {
      result = ApprovalResult.signedOut;
      title = "Couldn't send your answer";
      body = 'Sign in to Zinwe Business, then answer in Requests.';
    } on ApiError {
      result = ApprovalResult.failed;
      title = "Couldn't send your answer";
      body = 'Open Zinwe Business to answer.';
    }
    await bridge.show(
      LocalNotification(
        tag: tap.tag,
        channel: 'approval',
        kind: 'approval',
        title: title,
        body: body,
        link: tap.link,
        publicTitle: publicTitleFor('approval'),
      ),
    );
    return result;
  }
}

/// The native receiver's channel while an action tap is being handled.
const MethodChannel notifyBackgroundChannel = MethodChannel(
  'io.zinwe.core/notify_background',
);

/// The Approve / Decline entry: the native receiver starts a headless
/// engine on this function after the phone was unlocked. It asks for the
/// tap, answers it with the stored owner token, and says when it is done
/// so the receiver can finish.
@pragma('vm:entry-point')
Future<void> zinweNotifyDispatcher() async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  try {
    final tap = ApprovalTap.fromMap(
      await notifyBackgroundChannel.invokeMapMethod<Object?, Object?>('ready'),
    );
    if (tap != null) {
      final env = await AppEnvironment.load(tap.app);
      final tokens = SecureTokenStore(key: 'zinwe.${tap.app.apiName}.token');
      final http = ZinweHttp(
        baseUrl: env.apiBaseUrl,
        identity: env.identity,
        scheme: tap.app.authScheme,
        readToken: tokens.read,
        retryPolicy: RetryPolicy.none,
        connectTimeout: const Duration(seconds: 3),
        receiveTimeout: const Duration(seconds: 4),
      );
      try {
        await ApprovalDecider(
          api: OwnerApprovalsApi(http),
          bridge: const MethodChannelNotifyBridge(),
        ).answer(tap);
      } finally {
        await http.close();
      }
    }
  } on Object catch (e) {
    debugPrintType(e);
  } finally {
    try {
      await notifyBackgroundChannel.invokeMethod<void>('done');
    } on Object {
      // The receiver times out on its own.
    }
  }
}

/// Logs a type only, never a body or a token.
void debugPrintType(Object e) => debugPrint('zinwe push: ${e.runtimeType}');
