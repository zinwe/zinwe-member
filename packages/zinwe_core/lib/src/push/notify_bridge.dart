import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../env/app_kind.dart';
import 'push_channels.dart';
import 'push_data.dart';

/// A notification the app draws itself (data-only pushes, and the answer
/// that replaces an approval notification).
@immutable
final class LocalNotification {
  const LocalNotification({
    required this.tag,
    required this.channel,
    required this.title,
    this.kind,
    this.body,
    this.link,
    this.approval,
    this.publicTitle = 'New message',
  });

  /// One notification per tag: showing the same tag again replaces it.
  final String tag;
  final String channel;
  final String title;

  /// The push kind (`approval`…), handed back with the link on a tap.
  final String? kind;
  final String? body;

  /// The in-app link a tap opens (mapped by `resolvePushLink`).
  final String? link;

  /// When set (and answerable), Approve / Decline actions are drawn; they
  /// need the phone unlocked (`setAuthenticationRequired`, §3.1).
  final ApprovalAsk? approval;

  /// What the lock screen shows (visibility private, §3.1).
  final String publicTitle;

  Map<String, Object?> toMap() => {
    'tag': tag,
    'channel': channel,
    'title': title,
    'kind': kind ?? channel,
    'body': body,
    'link': link,
    'publicTitle': publicTitle,
    if (approval != null && approval!.answerable) ...{
      'workLogId': approval!.workLogId,
      'approvalType': approval!.type,
      'approveLabel': 'Approve',
      'declineLabel': 'Decline',
    },
  };

  @override
  bool operator ==(Object other) =>
      other is LocalNotification && mapEquals(other.toMap(), toMap());

  @override
  int get hashCode => Object.hashAll(toMap().values);

  @override
  String toString() => 'LocalNotification(${toMap()})';
}

/// A tapped app-drawn notification: its link and push kind.
typedef LaunchLink = ({String link, String? kind});

/// An Approve / Decline tap, handed to the background isolate by the
/// native receiver.
@immutable
final class ApprovalTap {
  const ApprovalTap({
    required this.app,
    required this.tag,
    required this.workLogId,
    required this.approve,
    this.title,
    this.link,
    this.type,
    this.locked = false,
  });

  static ApprovalTap? fromMap(Map<Object?, Object?>? map) {
    if (map == null) return null;
    final id = map['workLogId'];
    final tag = map['tag'];
    final approve = map['action'];
    final app = map['app'];
    if (id is! int || tag is! String || approve is! String) return null;
    return ApprovalTap(
      app: app == AppKind.member.apiName ? AppKind.member : AppKind.business,
      tag: tag,
      workLogId: id,
      approve: approve == 'approve',
      title: map['title'] is String ? map['title']! as String : null,
      link: map['link'] is String ? map['link']! as String : null,
      type: map['approvalType'] is String
          ? map['approvalType']! as String
          : null,
      // Anything but a plain false counts as locked: never send by mistake.
      locked: map['locked'] != false,
    );
  }

  final AppKind app;
  final String tag;
  final int workLogId;
  final bool approve;

  /// The ask's title, e.g. "Emily Carter asks for a break".
  final String? title;
  final String? link;

  /// The ask's type (`break`, `logout`), so a refused tap can be drawn
  /// again with its buttons.
  final String? type;

  /// The phone was locked when the button was tapped (Android 7–11 ignore
  /// `setAuthenticationRequired`): the answer is never sent then (§3.1).
  final bool locked;
}

/// The phone's notification side: channels, drawing, the launch link and
/// the background entry for action taps. Android only; elsewhere a no-op.
abstract interface class NotifyBridge {
  Future<void> createChannels(List<PushChannel> channels);
  Future<void> show(LocalNotification notification);
  Future<void> cancel(String tag);

  /// The link and kind of the app-drawn notification that launched or
  /// resumed the app, once.
  Future<LaunchLink?> takeLaunchLink();

  /// Where an Approve / Decline tap runs: a raw callback handle of
  /// `zinweNotifyDispatcher`, kept by the native side.
  Future<void> setBackgroundEntry(int handle, AppKind app);
}

/// The `io.zinwe.core/notify` channel of the zinwe_core Android plugin. A
/// missing plugin (tests, other platforms) is a no-op.
final class MethodChannelNotifyBridge implements NotifyBridge {
  const MethodChannelNotifyBridge();

  static const MethodChannel channel = MethodChannel('io.zinwe.core/notify');

  Future<T?> _call<T>(String method, [Object? args]) async {
    try {
      return await channel.invokeMethod<T>(method, args);
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<void> createChannels(List<PushChannel> channels) =>
      _call<void>('createChannels', [for (final c in channels) c.toMap()]);

  @override
  Future<void> show(LocalNotification notification) =>
      _call<void>('show', notification.toMap());

  @override
  Future<void> cancel(String tag) => _call<void>('cancel', {'tag': tag});

  @override
  Future<LaunchLink?> takeLaunchLink() async {
    final map = await _call<Map<Object?, Object?>>('takeLaunchLink');
    final link = map?['link'];
    if (link is! String || link.isEmpty) return null;
    final kind = map?['kind'];
    return (link: link, kind: kind is String ? kind : null);
  }

  @override
  Future<void> setBackgroundEntry(int handle, AppKind app) =>
      _call<void>('setBackgroundEntry', {'handle': handle, 'app': app.apiName});
}
