import 'package:material_ui/material_ui.dart';

import '../tokens/zinwe_colors.dart';
import '../tokens/zinwe_spacing.dart';
import '../tokens/zinwe_type.dart';

/// Where an own line stands (specs/v20.md §6.4, DECISIONS L43).
enum ZinweLineState {
  /// On the server; nobody has read it yet (or it is not an own line).
  sent,

  /// In the outbox: a clock and "Sending".
  sending,

  /// Gave up or refused: "Not sent · Tap to retry".
  failed,

  /// Read: a tick in orange, "Seen" or "Seen by N" for screen readers.
  seen,
}

/// One chat line as on the app ChatThread board: theirs on grey with the
/// sender's initials and name, mine on orange tint at the right, max 290
/// wide, the time (and an own line's state) under it.
class ZinweChatBubble extends StatelessWidget {
  const ZinweChatBubble({
    required this.body,
    required this.time,
    this.mine = false,
    this.senderName,
    this.initials,
    this.state = ZinweLineState.sent,
    this.seenBy = 0,
    this.edited = false,
    this.deleted = false,
    this.replyAuthor,
    this.replyText,
    this.onRetry,
    this.onLongPress,
    this.content,
    this.attachment,
    this.below = const [],
    super.key,
  });

  final String body;

  /// Drawn instead of [body]'s plain text (MB9b: text with links).
  final Widget? content;

  /// A file card, voice note or Secret card above the words (MB9b).
  final Widget? attachment;

  /// Smart chips, code and link cards under the words (MB9b).
  final List<Widget> below;

  /// Already formatted ("2:36 PM").
  final String time;
  final bool mine;

  /// Theirs: shown above the bubble with [initials] in the avatar.
  final String? senderName;
  final String? initials;
  final ZinweLineState state;

  /// Group chats: how many have read it ("Seen by 4"); 0 or 1 says "Seen".
  final int seenBy;
  final bool edited;
  final bool deleted;

  /// A quoted line this one answers.
  final String? replyAuthor;
  final String? replyText;

  /// A failed line: tapping "Tap to retry" sends it again.
  final VoidCallback? onRetry;
  final VoidCallback? onLongPress;

  static const double maxWidth = 290;

  /// The words L43 uses for read marks.
  static String seenLabel(int seenBy) =>
      seenBy > 1 ? 'Seen by $seenBy' : 'Seen';

  @override
  Widget build(BuildContext context) {
    final bubble = _bubble();
    final meta = _meta();
    if (mine) {
      return Align(
        alignment: Alignment.centerRight,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: maxWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [bubble, const SizedBox(height: 3), meta],
          ),
        ),
      );
    }
    final initials = this.initials;
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: maxWidth + 36),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (initials != null) ...[
              ZinweAvatar(initials: initials),
              const SizedBox(width: ZinweSpacing.x2),
            ],
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [meta, const SizedBox(height: 3), bubble],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bubble() {
    final radius = mine
        ? const BorderRadius.only(
            topLeft: Radius.circular(ZinweRadii.bubble),
            topRight: Radius.circular(ZinweRadii.bubble),
            bottomLeft: Radius.circular(ZinweRadii.bubble),
            bottomRight: Radius.circular(ZinweRadii.bubbleTail),
          )
        : const BorderRadius.only(
            topLeft: Radius.circular(ZinweRadii.bubble),
            topRight: Radius.circular(ZinweRadii.bubble),
            bottomLeft: Radius.circular(ZinweRadii.bubbleTail),
            bottomRight: Radius.circular(ZinweRadii.bubble),
          );
    final replyText = this.replyText;
    final text = deleted
        ? Text(
            'This message was deleted',
            style: ZinweType.chat.copyWith(
              color: ZinweColors.muted,
              fontStyle: FontStyle.italic,
            ),
          )
        : content ?? Text(body, style: ZinweType.chat);
    final attachment = deleted ? null : this.attachment;
    final showText = deleted || content != null || body.isNotEmpty;
    return GestureDetector(
      onLongPress: deleted ? null : onLongPress,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: mine ? ZinweColors.accentTint : ZinweColors.surface2,
          borderRadius: radius,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (replyText != null && !deleted) ...[
                _Quote(author: replyAuthor, text: replyText),
                const SizedBox(height: 6),
              ],
              if (attachment != null) ...[
                attachment,
                if (showText) const SizedBox(height: 6),
              ],
              if (showText || attachment == null) text,
              if (!deleted)
                for (final w in below) ...[const SizedBox(height: 6), w],
            ],
          ),
        ),
      ),
    );
  }

  Widget _meta() {
    final name = senderName;
    final children = <Widget>[
      if (!mine && name != null)
        Text(
          name,
          style: ZinweType.small.copyWith(
            fontWeight: FontWeight.w600,
            color: ZinweColors.ink,
          ),
        ),
      if (state != ZinweLineState.sending && state != ZinweLineState.failed)
        Text(time, style: ZinweType.small),
      if (edited && !deleted) const Text('Edited', style: ZinweType.small),
      if (mine) ..._state(),
    ];
    return Wrap(
      spacing: mine ? 4 : 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: children,
    );
  }

  List<Widget> _state() => switch (state) {
    ZinweLineState.sent => const [],
    ZinweLineState.sending => const [
      Icon(Icons.schedule, size: 14, color: ZinweColors.muted),
      Text('Sending', style: ZinweType.small),
    ],
    ZinweLineState.failed => [
      Semantics(
        button: true,
        label: 'Not sent. Tap to retry',
        excludeSemantics: true,
        child: InkWell(
          onTap: onRetry,
          borderRadius: BorderRadius.circular(ZinweRadii.control),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: ZinweSpacing.touchTarget,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline,
                  size: 14,
                  color: ZinweColors.danger,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    'Not sent · Tap to retry',
                    style: ZinweType.small.copyWith(
                      color: ZinweColors.danger,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ],
    ZinweLineState.seen => [
      Semantics(
        label: seenLabel(seenBy),
        child: const Icon(
          Icons.done_all,
          size: 15,
          color: ZinweColors.accentText,
        ),
      ),
    ],
  };
}

class _Quote extends StatelessWidget {
  const _Quote({required this.author, required this.text});

  final String? author;
  final String text;

  @override
  Widget build(BuildContext context) {
    final author = this.author;
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(left: BorderSide(color: ZinweColors.accent, width: 3)),
      ),
      child: Padding(
        padding: const EdgeInsets.only(left: ZinweSpacing.x2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (author != null)
              Text(
                author,
                style: ZinweType.small.copyWith(
                  fontWeight: FontWeight.w600,
                  color: ZinweColors.ink,
                ),
              ),
            Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: ZinweType.small.copyWith(color: ZinweColors.ink2),
            ),
          ],
        ),
      ),
    );
  }
}

/// A 28 circle with initials (11/700), orange tint (app ChatThread board).
class ZinweAvatar extends StatelessWidget {
  const ZinweAvatar({required this.initials, this.size = 28, super.key});

  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: ZinweColors.accentTint,
        shape: BoxShape.circle,
      ),
      child: Text(
        initials,
        style: TextStyle(
          fontFamily: ZinweType.family,
          package: 'zinwe_ui',
          fontSize: size * 11 / 28,
          fontWeight: FontWeight.w700,
          color: ZinweColors.warn,
        ),
      ),
    ),
  );
}

/// The day between lines: a 24-high grey pill, 12/600 ("Today").
class ZinweDatePill extends StatelessWidget {
  const ZinweDatePill(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: ZinweColors.surface2,
        borderRadius: BorderRadius.circular(ZinweRadii.pill),
      ),
      child: Text(
        label,
        style: ZinweType.pill.copyWith(color: ZinweColors.ink2),
      ),
    ),
  );
}
