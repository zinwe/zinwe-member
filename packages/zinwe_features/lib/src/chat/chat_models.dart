import 'package:flutter/foundation.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

/// One row of the chat list.
@immutable
final class ChatSummary {
  const ChatSummary({
    required this.key,
    required this.title,
    this.group = false,
    this.admin = false,
    this.unread = 0,
    this.muted = false,
    this.pinned = false,
    this.lastText = '',
    this.lastMine = false,
    this.lastSeen = false,
    this.lastAt,
  });

  /// The store key: `g12`, or `admin` for the member's admin chat.
  final String key;
  final String title;
  final bool group;
  final bool admin;
  final int unread;
  final bool muted;
  final bool pinned;
  final String lastText;

  /// The last line is mine: the row shows "You:" and its tick (board
  /// ChatList-all).
  final bool lastMine;

  /// My last line was seen by someone else (double tick, L43).
  final bool lastSeen;
  final DateTime? lastAt;
}

/// One bubble of a thread: a line from the store, or a line still in the
/// outbox.
@immutable
final class ChatLineView {
  const ChatLineView({
    required this.body,
    required this.at,
    this.id,
    this.clientRef,
    this.mine = false,
    this.sender = '',
    this.state = ZinweLineState.sent,
    this.seenBy = 0,
    this.edited = false,
    this.deleted = false,
    this.replyAuthor,
    this.replyText,
    this.file,
    this.secret,
  });

  /// The server id; null while in the outbox.
  final int? id;

  /// The outbox ref of a line not on the server yet.
  final String? clientRef;
  final String body;
  final DateTime at;
  final bool mine;
  final String sender;
  final ZinweLineState state;

  /// Readers other than me (L43: "Seen" / "Seen by N").
  final int seenBy;
  final bool edited;
  final bool deleted;
  final String? replyAuthor;
  final String? replyText;

  /// The file on the line (FileJSON), or the file still on its way.
  final ChatFile? file;

  /// A Secret card on the line: its id and title only (v20 §6.1).
  final SecretCardRef? secret;

  bool get pending => id == null;
}

/// A chat line's Secret card as the phone keeps it: the note id and its
/// title, never the value (v20 §6.1; the line field is not in the contract
/// yet, so nothing reads one from the wire).
@immutable
final class SecretCardRef {
  const SecretCardRef({required this.noteId, required this.title});

  final int noteId;
  final String title;
}
