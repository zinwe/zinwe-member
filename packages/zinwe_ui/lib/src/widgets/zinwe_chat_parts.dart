import 'package:material_ui/material_ui.dart';

import '../tokens/zinwe_colors.dart';
import '../tokens/zinwe_spacing.dart';
import '../tokens/zinwe_type.dart';

/// MB9b smart chip (web `chat/classify.ts`, L44): a phone number, an
/// e-mail address, a sign-in code or an address found in a line, with its
/// one action ("Call", "Email", "Open map") and Copy. A sign-in code is
/// drawn big, in groups, with Copy only.
class ZinweSmartChip extends StatelessWidget {
  const ZinweSmartChip({
    required this.label,
    required this.value,
    this.action,
    this.onAction,
    this.onCopy,
    this.big = false,
    super.key,
  });

  /// "Phone number", "Email address", "Sign-in code", "Address".
  final String label;
  final String value;

  /// "Call", "Email", "Open map"; null: Copy only.
  final String? action;
  final VoidCallback? onAction;
  final VoidCallback? onCopy;

  /// A sign-in code: 22/700 with even-width digits.
  final bool big;

  @override
  Widget build(BuildContext context) {
    final action = this.action;
    return Semantics(
      container: true,
      label: '$label, $value',
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        decoration: BoxDecoration(
          color: ZinweColors.surface,
          border: Border.all(color: ZinweColors.line),
          borderRadius: BorderRadius.circular(ZinweRadii.button),
        ),
        child: Row(
          children: [
            Expanded(
              child: ExcludeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(label, style: ZinweType.small),
                    Text(
                      value,
                      style: big
                          ? ZinweType.mono.copyWith(
                              fontSize: 22,
                              height: 30 / 22,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.5,
                            )
                          : ZinweType.body.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                    ),
                  ],
                ),
              ),
            ),
            if (action != null)
              TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, ZinweSpacing.touchTarget),
                  foregroundColor: ZinweColors.accentText,
                ),
                child: Text(action),
              ),
            IconButton(
              icon: const Icon(Icons.copy_rounded, size: 18),
              tooltip: 'Copy',
              onPressed: onCopy,
            ),
          ],
        ),
      ),
    );
  }
}

/// A fenced code block in a line: mono on grey, with Copy.
class ZinweCodeCard extends StatelessWidget {
  const ZinweCodeCard({required this.code, this.onCopy, super.key});

  final String code;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: ZinweColors.surface2,
      border: Border.all(color: ZinweColors.line),
      borderRadius: BorderRadius.circular(ZinweRadii.control),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            const SizedBox(width: 10),
            const Expanded(child: Text('Code', style: ZinweType.small)),
            IconButton(
              icon: const Icon(Icons.copy_rounded, size: 16),
              tooltip: 'Copy code',
              onPressed: onCopy,
            ),
          ],
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
          child: Text(code, style: ZinweType.mono),
        ),
      ],
    ),
  );
}

/// A link card under a line (C43): the page's title and its site.
class ZinweLinkCard extends StatelessWidget {
  const ZinweLinkCard({
    required this.url,
    this.title,
    this.site,
    this.onTap,
    super.key,
  });

  final String url;
  final String? title;
  final String? site;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final host = Uri.tryParse(url)?.host ?? url;
    final title = this.title;
    return Semantics(
      link: true,
      label: title == null || title.isEmpty ? url : '$title, $host',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(ZinweRadii.button),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: ZinweColors.surface,
            border: Border.all(color: ZinweColors.line),
            borderRadius: BorderRadius.circular(ZinweRadii.button),
          ),
          child: Row(
            children: [
              const Icon(Icons.link, size: 18, color: ZinweColors.muted),
              const SizedBox(width: ZinweSpacing.x2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title == null || title.isEmpty ? url : title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ZinweType.label,
                    ),
                    Text(
                      site == null || site!.isEmpty ? host : site!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ZinweType.small,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The icon for a file kind (FileJSON `kind`).
IconData zinweFileIcon(String kind) => switch (kind) {
  'image' => Icons.image_outlined,
  'video' => Icons.movie_outlined,
  'audio' => Icons.graphic_eq,
  'document' => Icons.description_outlined,
  'archive' => Icons.folder_zip_outlined,
  _ => Icons.insert_drive_file_outlined,
};

/// A file on a line or a task (app ChatThread / TaskOpen boards): its icon,
/// name, "2.4 MB · on Google Drive" and "Open". While it uploads, a bar
/// and Cancel; when it stopped, the reason in red and "Try again".
class ZinweFileCard extends StatelessWidget {
  const ZinweFileCard({
    required this.name,
    required this.subtitle,
    this.kind = 'file',
    this.actionLabel = 'Open',
    this.onAction,
    this.progress,
    this.problem,
    this.onRetry,
    this.onCancel,
    this.busy = false,
    this.onRemove,
    super.key,
  });

  final String name;

  /// "2.4 MB · on Google Drive", "Opens while Asha's PC is on".
  final String subtitle;
  final String kind;
  final String actionLabel;

  /// Null: no action (a file that can't open now).
  final VoidCallback? onAction;

  /// 0..1 while the bytes go to Drive.
  final double? progress;

  /// Why it stopped ("isn't shared any more", "couldn't be sent").
  final String? problem;
  final VoidCallback? onRetry;
  final VoidCallback? onCancel;

  /// Opening (downloading): a small spinner instead of the action.
  final bool busy;

  /// The member's own attachment on a task: "Remove".
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final progress = this.progress;
    final problem = this.problem;
    Widget? trailing;
    if (busy) {
      trailing = const Padding(
        padding: EdgeInsets.all(12),
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    } else if (progress != null && onCancel != null) {
      trailing = IconButton(
        icon: const Icon(Icons.close, size: 18),
        tooltip: 'Cancel',
        onPressed: onCancel,
      );
    } else if (problem != null && onRetry != null) {
      trailing = TextButton(
        onPressed: onRetry,
        style: TextButton.styleFrom(
          minimumSize: const Size(0, ZinweSpacing.touchTarget),
          foregroundColor: ZinweColors.accentText,
        ),
        child: const Text('Try again'),
      );
    } else if (onAction != null) {
      trailing = TextButton(
        onPressed: onAction,
        style: TextButton.styleFrom(
          minimumSize: const Size(0, ZinweSpacing.touchTarget),
          foregroundColor: ZinweColors.accentText,
        ),
        child: Text(actionLabel),
      );
    }
    // The bar and the reason run under the whole card: a narrow bubble
    // with Try again and Remove would squeeze them into a column of words.
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 4, 10),
      decoration: BoxDecoration(
        color: ZinweColors.surface,
        border: Border.all(color: ZinweColors.line),
        borderRadius: BorderRadius.circular(ZinweRadii.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: ZinweColors.surface2,
                  borderRadius: BorderRadius.circular(ZinweRadii.control),
                ),
                child: Icon(
                  zinweFileIcon(kind),
                  size: 20,
                  color: ZinweColors.ink2,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ZinweType.label.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ZinweType.small,
                    ),
                  ],
                ),
              ),
              ?trailing,
              if (onRemove != null)
                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 18),
                  tooltip: 'Remove',
                  onPressed: onRemove,
                ),
            ],
          ),
          if (progress != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(50, 6, 6, 0),
              child: Semantics(
                label: 'Uploading',
                value: '${(progress * 100).round()}%',
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 4,
                  color: ZinweColors.accent,
                  backgroundColor: ZinweColors.surface2,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          if (problem != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(50, 4, 6, 0),
              child: Text(
                problem,
                style: ZinweType.small.copyWith(color: ZinweColors.danger),
              ),
            ),
        ],
      ),
    );
  }
}

/// A voice note (core C46, app ChatThread board): a black play circle, 36
/// bars, the time ("0:31", then "0:12 / 0:31") and the speed pill
/// (1× / 1.5× / 2×). [note] says why it can't play now.
class ZinweVoiceNoteBar extends StatelessWidget {
  const ZinweVoiceNoteBar({
    required this.bars,
    required this.duration,
    this.position = Duration.zero,
    this.playing = false,
    this.started = false,
    this.loading = false,
    this.speed = 1,
    this.onToggle,
    this.onSpeed,
    this.note,
    super.key,
  });

  /// Heights 0.2..1 (web `waveBars`).
  final List<double> bars;
  final Duration duration;
  final Duration position;
  final bool playing;

  /// Played once: the time shows "position / length".
  final bool started;
  final bool loading;
  final double speed;
  final VoidCallback? onToggle;
  final VoidCallback? onSpeed;
  final String? note;

  /// `0:31`.
  static String clock(Duration d) {
    final s = d.inSeconds < 0 ? 0 : d.inSeconds;
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  /// `1×`, `1.5×`, `2×` (the boards' times sign).
  static String speedLabel(double speed) =>
      '${speed == speed.roundToDouble() ? speed.toInt() : speed}×';

  @override
  Widget build(BuildContext context) {
    final total = duration.inMilliseconds;
    final played = total == 0
        ? 0.0
        : (position.inMilliseconds / total).clamp(0.0, 1.0);
    final time = started
        ? '${clock(position)} / ${clock(duration)}'
        : clock(duration);
    final note = this.note;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              button: true,
              label: playing ? 'Pause voice note' : 'Play voice note',
              excludeSemantics: true,
              child: InkWell(
                onTap: onToggle,
                customBorder: const CircleBorder(),
                child: SizedBox(
                  width: ZinweSpacing.touchTarget,
                  height: ZinweSpacing.touchTarget,
                  child: Center(
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: onToggle == null
                            ? ZinweColors.faint
                            : ZinweColors.ink,
                        shape: BoxShape.circle,
                      ),
                      child: loading
                          ? const Padding(
                              padding: EdgeInsets.all(10),
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: ZinweColors.surface,
                              ),
                            )
                          : Icon(
                              playing ? Icons.pause : Icons.play_arrow,
                              size: 20,
                              color: ZinweColors.surface,
                            ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            // As many bars as fit: a narrow bubble drops some, evenly.
            Flexible(
              child: ExcludeSemantics(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final fit = box.maxWidth.isFinite
                        ? (box.maxWidth / 4).floor().clamp(0, bars.length)
                        : bars.length;
                    return SizedBox(
                      height: 28,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < fit; i++)
                            Container(
                              width: 2.5,
                              height:
                                  4 +
                                  24 *
                                      bars[i * bars.length ~/ fit].clamp(
                                        0.0,
                                        1.0,
                                      ),
                              margin: const EdgeInsets.symmetric(
                                horizontal: 0.75,
                              ),
                              decoration: BoxDecoration(
                                color: (i + 0.5) / fit <= played
                                    ? ZinweColors.ink
                                    : ZinweColors.lineStrong,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(width: ZinweSpacing.x2),
            Semantics(
              label: started
                  ? '${clock(position)} of ${clock(duration)}'
                  : clock(duration),
              excludeSemantics: true,
              child: Text(time, style: ZinweType.mono),
            ),
            const SizedBox(width: 6),
            Semantics(
              button: true,
              label: 'Play speed ${speedLabel(speed)}',
              excludeSemantics: true,
              child: InkWell(
                key: const ValueKey('voice-speed'),
                onTap: onSpeed,
                borderRadius: BorderRadius.circular(ZinweRadii.pill),
                // The pill stays small; its tap area is 48 dp (a11y).
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  child: Center(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 36),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: ZinweColors.surface2,
                        borderRadius: BorderRadius.circular(ZinweRadii.pill),
                      ),
                      child: Text(speedLabel(speed), style: ZinweType.pill),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        if (note != null)
          Padding(
            padding: const EdgeInsets.only(top: 2, left: 4),
            child: Text(note, style: ZinweType.small),
          ),
      ],
    );
  }
}

/// A chat line that holds a Secret card (v20 §6.1): its label only, never
/// the value; it opens in Notes, where the card asks to unlock.
class ZinweSecretCardBubble extends StatelessWidget {
  const ZinweSecretCardBubble({required this.title, this.onOpen, super.key});

  final String title;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: onOpen != null,
    label: 'Secret card, $title. Opens in Notes',
    excludeSemantics: true,
    child: InkWell(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(ZinweRadii.card),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: ZinweColors.ink,
          borderRadius: BorderRadius.circular(ZinweRadii.card),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: ZinweColors.surface.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(ZinweRadii.control),
              ),
              child: const Icon(
                Icons.lock_outline,
                size: 18,
                color: ZinweColors.accentOnInk,
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Secret card',
                    style: ZinweType.small.copyWith(
                      color: ZinweColors.accentOnInk,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: ZinweType.label.copyWith(
                      color: ZinweColors.surface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    'Open in Notes',
                    style: ZinweType.small.copyWith(color: ZinweColors.faint),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// One tile of the attach sheet ("Add to this chat"): Camera, Gallery,
/// Files, Google Drive, New task, A note.
class ZinweAttachTile extends StatelessWidget {
  const ZinweAttachTile({
    required this.icon,
    required this.label,
    this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;

  /// Null: shown greyed out.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    return Semantics(
      button: true,
      enabled: on,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(ZinweRadii.card),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: ZinweSpacing.x2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: on ? ZinweColors.accentTint : ZinweColors.surface2,
                  borderRadius: BorderRadius.circular(ZinweRadii.card),
                ),
                child: Icon(
                  icon,
                  size: 22,
                  color: on ? ZinweColors.accentText : ZinweColors.faint,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                style: ZinweType.small.copyWith(
                  color: on ? ZinweColors.ink : ZinweColors.faint,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The attach sheet's body: tiles three to a row and the line under them.
class ZinweAttachGrid extends StatelessWidget {
  const ZinweAttachGrid({required this.tiles, this.footer, super.key});

  final List<ZinweAttachTile> tiles;

  /// "Photos and files you send go to {Company}'s Google Drive, so
  /// everyone can open them."
  final String? footer;

  @override
  Widget build(BuildContext context) {
    final footer = this.footer;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < tiles.length; i += 3)
          Row(
            children: [
              for (var j = i; j < i + 3; j++)
                Expanded(child: j < tiles.length ? tiles[j] : const SizedBox()),
            ],
          ),
        if (footer != null) ...[
          const SizedBox(height: ZinweSpacing.x3),
          Text(footer, textAlign: TextAlign.center, style: ZinweType.small),
        ],
      ],
    );
  }
}
