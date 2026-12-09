/// Live channel wire shapes the app sees (core §3). Port of the web client's
/// `types.ts`; frames themselves stay raw JSON maps and are read leniently by
/// the machine.
library;

import 'package:flutter/foundation.dart';

/// One event as the app sees it (envelope §3.6, minus the frame's own `t`
/// and `cursor`).
@immutable
final class LiveEvent {
  const LiveEvent({
    required this.id,
    required this.type,
    required this.at,
    required this.data,
    this.fetch = false,
  });

  /// Outbox row id (string of digits). Dedupe key.
  final String id;

  /// Event name from §3.7 (`chat.message.new`, `task.upsert`, …).
  final String type;

  /// Server time the change was saved (UTC, microseconds).
  final String at;
  final Object? data;

  /// R5: [data] holds only the id keys; reload the object over REST
  /// (`reloadTarget`).
  final bool fetch;

  @override
  String toString() => 'LiveEvent($id, $type)';
}

/// What a transport call returned. [HttpFail.status] 0 = the network failed
/// (no answer). The body is the parsed JSON when there was one.
@immutable
sealed class HttpResult {
  const HttpResult();
}

final class HttpOk extends HttpResult {
  const HttpOk(this.body);
  final Object? body;
}

final class HttpFail extends HttpResult {
  const HttpFail(this.status, [this.body]);
  final int status;
  final Object? body;
}

/// Sent in the `auth` frame: `{"app": "android", "version": "1.7.0"}`.
@immutable
final class LiveClientInfo {
  const LiveClientInfo({required this.app, required this.version});

  final String app;
  final String version;

  Map<String, Object?> toJson() => {'app': app, 'version': version};
}

/// What the app keeps between runs (§3.8 "Client persistence").
@immutable
final class StoredCursor {
  const StoredCursor({required this.subject, required this.cursor});

  final String subject;
  final String cursor;

  @override
  bool operator ==(Object other) =>
      other is StoredCursor &&
      other.subject == subject &&
      other.cursor == cursor;

  @override
  int get hashCode => Object.hash(subject, cursor);

  @override
  String toString() => 'StoredCursor($subject, $cursor)';
}

/// Who is typing (§3.5 `typing` frame `by`).
@immutable
final class TypingBy {
  const TypingBy({required this.kind, this.memberId, required this.name});

  factory TypingBy.fromJson(Object? json) {
    final m = json is Map ? json : const <String, Object?>{};
    final id = m['member_id'];
    return TypingBy(
      kind: '${m['kind'] ?? ''}',
      memberId: id is num ? id.toInt() : null,
      name: '${m['name'] ?? ''}',
    );
  }

  /// `owner` or `member`.
  final String kind;
  final int? memberId;
  final String name;

  @override
  bool operator ==(Object other) =>
      other is TypingBy &&
      other.kind == kind &&
      other.memberId == memberId &&
      other.name == name;

  @override
  int get hashCode => Object.hash(kind, memberId, name);
}
