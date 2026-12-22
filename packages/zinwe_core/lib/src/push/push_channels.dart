import 'package:flutter/foundation.dart';

import '../env/app_kind.dart';

/// Android notification importance, as `NotificationManager` numbers it.
enum ChannelImportance {
  low(2),
  normal(3),
  high(4);

  const ChannelImportance(this.android);
  final int android;
}

/// One Android notification channel (specs/v20.md §3.1). Every channel's
/// lock-screen visibility is private.
@immutable
final class PushChannel {
  const PushChannel({
    required this.id,
    required this.name,
    required this.description,
    this.importance = ChannelImportance.high,
    this.silent = false,
  });

  /// Matches the server's `channel_id` (core §5.2).
  final String id;
  final String name;
  final String description;
  final ChannelImportance importance;

  /// No sound, no vibration (the `quiet` channel).
  final bool silent;

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'description': description,
    'importance': importance.android,
    'silent': silent,
  };
}

/// The five channels per app (§3.1): names differ, ids do not. All are
/// high but `quiet` (low, silent) and the member's `approval` (default).
List<PushChannel> pushChannelsFor(AppKind app) => switch (app) {
  AppKind.member => const [
    PushChannel(
      id: 'chat',
      name: 'Messages',
      description: 'Lines in your chats and from the admin.',
    ),
    PushChannel(
      id: 'task',
      name: 'Tasks',
      description: 'Tasks given to you, changed or due.',
    ),
    PushChannel(
      id: 'approval',
      name: 'Break and log-out answers',
      description: 'When your break or log-out ask is answered.',
      importance: ChannelImportance.normal,
    ),
    PushChannel(
      id: 'alert',
      name: 'Alerts on your PC',
      description: 'Alerts about your own PC.',
    ),
    PushChannel(
      id: 'quiet',
      name: 'Quiet hours',
      description: 'Anything that arrives in your quiet hours. No sound.',
      importance: ChannelImportance.low,
      silent: true,
    ),
  ],
  AppKind.business => const [
    PushChannel(
      id: 'chat',
      name: 'Messages',
      description: 'Replies from your team.',
    ),
    PushChannel(
      id: 'task',
      name: 'Tasks that need you',
      description: 'Help asked, and done tasks waiting for your OK.',
    ),
    PushChannel(
      id: 'approval',
      name: 'Requests',
      description: 'Break and log-out asks, with Approve and Decline.',
    ),
    PushChannel(
      id: 'alert',
      name: 'PC alerts',
      description: 'Alerts from your team’s PCs.',
    ),
    PushChannel(
      id: 'quiet',
      name: 'Quiet hours',
      description: 'Anything that arrives in your quiet hours. No sound.',
      importance: ChannelImportance.low,
      silent: true,
    ),
  ],
};
