import 'dart:convert';

import 'package:flutter/foundation.dart';

/// The `data` of a Zinwe FCM message (core §5.4, §5.5). Every value is a
/// string on the wire; anything missing or odd is read as absent, never
/// thrown.
@immutable
final class PushData {
  const PushData({
    required this.kind,
    this.version = '1',
    this.id,
    this.link,
    this.cursor,
    this.subject,
    this.channel,
    this.title,
    this.body,
    this.approval,
  });

  /// Reads FCM `data`. Returns null when it is not a Zinwe push (no `kind`).
  static PushData? parse(Map<String, Object?> data) {
    String? text(String key) {
      final v = data[key];
      if (v == null) return null;
      final s = '$v'.trim();
      return s.isEmpty ? null : s;
    }

    final kind = text('kind');
    if (kind == null) return null;
    return PushData(
      kind: kind,
      version: text('v') ?? '1',
      id: text('id'),
      link: text('link'),
      cursor: text('cursor'),
      subject: text('subject'),
      channel: text('channel'),
      title: text('title'),
      body: text('body'),
      approval: ApprovalAsk.parse(data['approval']),
    );
  }

  /// `chat`, `task`, `approval` or `alert`.
  final String kind;
  final String version;

  /// The item id, e.g. `approval-981` (also the notification's tag).
  final String? id;

  /// An in-app route; mapped by `resolvePushLink`, never opened as a URL.
  final String? link;

  /// The live cursor at send time: only a reason to catch up (C44).
  final String? cursor;
  final String? subject;

  /// Set on data-only messages: the Android channel to draw on.
  final String? channel;
  final String? title;
  final String? body;

  /// An owner's break / log-out ask with Approve / Decline (§5.5).
  final ApprovalAsk? approval;

  /// Data-only: the app draws the notification itself.
  bool get dataOnly => title != null && channel != null;
}

/// `data.approval`, a JSON string with `type` (`break` or `logout`), `id`
/// (the WorkLog id) and `actions` (`approve`, `decline`).
@immutable
final class ApprovalAsk {
  const ApprovalAsk({
    required this.type,
    required this.workLogId,
    this.actions = const [],
  });

  static ApprovalAsk? parse(Object? raw) {
    Object? json = raw;
    if (raw is String) {
      try {
        json = jsonDecode(raw);
      } on FormatException {
        return null;
      }
    }
    if (json is! Map) return null;
    final type = json['type'];
    final id = json['id'];
    final workLogId = id is int
        ? id
        : (id is num ? id.toInt() : int.tryParse('${id ?? ''}'));
    if (type is! String || workLogId == null || workLogId <= 0) return null;
    final actions = json['actions'];
    return ApprovalAsk(
      type: type,
      workLogId: workLogId,
      actions: [
        if (actions is List)
          for (final a in actions)
            if (a == 'approve' || a == 'decline') a as String,
      ],
    );
  }

  /// `break` or `logout` (`leave` is reserved and has no actions).
  final String type;
  final int workLogId;
  final List<String> actions;

  /// The ask types that take Approve / Decline (core §5.5). `leave` is
  /// reserved and must never post its id to the WorkLog decision route
  /// (a1c #15), even if a server sent it with actions.
  static const Set<String> answerableTypes = {'break', 'logout'};

  /// Approve / Decline buttons are drawn only for a break or log-out ask
  /// that offers both.
  bool get answerable =>
      answerableTypes.contains(type) &&
      actions.contains('approve') &&
      actions.contains('decline');
}
