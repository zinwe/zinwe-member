import 'package:material_ui/material_ui.dart';

import '../tokens/zinwe_colors.dart';
import '../tokens/zinwe_spacing.dart';
import '../tokens/zinwe_type.dart';

/// A pill's colours (app Tasks board).
enum ZinwePillTone {
  /// Due today, needs a look: orange tint, brown text.
  warn(ZinweColors.accentTint, ZinweColors.warn),

  /// Plain facts (a group, "Personal"): grey.
  neutral(ZinweColors.surface2, ZinweColors.ink2),

  /// Late, high priority: red tint.
  danger(ZinweColors.dangerTint, ZinweColors.danger),

  /// Done, approved: green tint.
  ok(ZinweColors.okTint, ZinweColors.ok);

  const ZinwePillTone(this.background, this.foreground);

  final Color background;
  final Color foreground;
}

/// A 24-high rounded label: "Today", "High", "Late 2 days".
class ZinwePill extends StatelessWidget {
  const ZinwePill(this.label, {this.tone = ZinwePillTone.neutral, super.key});

  final String label;
  final ZinwePillTone tone;

  @override
  Widget build(BuildContext context) => Container(
    height: 24,
    padding: const EdgeInsets.symmetric(horizontal: 9),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: tone.background,
      borderRadius: BorderRadius.circular(ZinweRadii.pill),
    ),
    child: Text(
      label,
      maxLines: 1,
      style: ZinweType.pill.copyWith(color: tone.foreground),
    ),
  );
}

/// "OPEN · 3": a list section heading (12/600 capitals, muted).
class ZinweSectionHeader extends StatelessWidget {
  const ZinweSectionHeader(this.label, {this.count, super.key});

  final String label;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final count = this.count;
    final text = count == null ? label : '$label · $count';
    return Semantics(
      header: true,
      child: Text(text.toUpperCase(), style: ZinweType.section),
    );
  }
}

/// One task on the app Tasks board.
///
/// * Open: a 24 checkbox in a 44 target ([onCheck]), the title 16/600,
///   [pills] and a [subtitle], a chevron.
/// * Done: on #fafafa, a green tick, the title 15/500; while the 5-minute
///   window runs, an "Undo m:ss" button ([undoLeft], [onUndo]); after it a
///   lock ([locked]).
class ZinweTaskCard extends StatelessWidget {
  const ZinweTaskCard({
    required this.title,
    this.pills = const [],
    this.subtitle,
    this.done = false,
    this.onCheck,
    this.onTap,
    this.undoLeft,
    this.onUndo,
    this.locked = false,
    this.pending = false,
    super.key,
  });

  final String title;
  final List<ZinwePill> pills;
  final String? subtitle;
  final bool done;

  /// Open cards: marks it done. Null hides nothing but disables the box.
  final VoidCallback? onCheck;
  final VoidCallback? onTap;

  /// Time left to undo (done cards). Null or zero: no button.
  final Duration? undoLeft;
  final VoidCallback? onUndo;

  /// The undo window closed: a lock instead of the button.
  final bool locked;

  /// A change waiting in the outbox: a small clock after the subtitle.
  final bool pending;

  /// `4:59`, the Undo button's countdown.
  static String countdown(Duration left) {
    final s = left.inSeconds.clamp(0, 99 * 60);
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) => done ? _done() : _open();

  Widget _shell({
    required Color background,
    required EdgeInsets padding,
    required List<Widget> children,
    double minHeight = 0,
  }) => Container(
    constraints: BoxConstraints(minHeight: minHeight),
    decoration: BoxDecoration(
      color: background,
      border: Border.all(color: ZinweColors.line),
      borderRadius: BorderRadius.circular(ZinweRadii.bubble),
    ),
    padding: padding,
    child: Row(children: children),
  );

  Widget _open() {
    final subtitle = this.subtitle;
    return _shell(
      background: ZinweColors.surface,
      padding: const EdgeInsets.fromLTRB(4, 6, 12, 6),
      children: [
        Semantics(
          button: true,
          label: 'Mark done',
          excludeSemantics: true,
          child: InkResponse(
            onTap: onCheck,
            radius: 22,
            child: SizedBox.square(
              dimension: ZinweSpacing.touchTarget,
              child: Center(
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: ZinweColors.surface,
                    border: Border.all(color: ZinweColors.faint, width: 2),
                    borderRadius: BorderRadius.circular(ZinweRadii.control),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 2),
        Expanded(
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: ZinweType.cardTitle),
                  if (pills.isNotEmpty || subtitle != null || pending) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ...pills,
                        if (subtitle != null)
                          Text(subtitle, style: ZinweType.small),
                        if (pending) const _PendingMark(),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        const ExcludeSemantics(
          child: Icon(Icons.chevron_right, size: 18, color: ZinweColors.muted),
        ),
      ],
    );
  }

  Widget _done() {
    final subtitle = this.subtitle;
    final left = undoLeft;
    final canUndo = left != null && left > Duration.zero && onUndo != null;
    return _shell(
      background: ZinweColors.doneSurface,
      padding: const EdgeInsets.fromLTRB(4, 6, 8, 6),
      minHeight: 64,
      children: [
        ExcludeSemantics(
          child: SizedBox.square(
            dimension: ZinweSpacing.touchTarget,
            child: Center(
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: ZinweColors.ok,
                  borderRadius: BorderRadius.circular(ZinweRadii.control),
                ),
                child: const Icon(
                  Icons.check,
                  size: 16,
                  color: ZinweColors.surface,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 2),
        Expanded(
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: ZinweType.cardTitleDone),
                  if (subtitle != null || pending) ...[
                    const SizedBox(height: 2),
                    Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (subtitle != null)
                          Text(subtitle, style: ZinweType.small),
                        if (pending) const _PendingMark(),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        if (canUndo)
          OutlinedButton.icon(
            onPressed: onUndo,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, ZinweSpacing.touchTarget),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              foregroundColor: ZinweColors.ink,
              backgroundColor: ZinweColors.surface,
              side: const BorderSide(color: ZinweColors.ink),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(ZinweRadii.button),
              ),
              textStyle: ZinweType.button,
            ),
            icon: const Icon(Icons.undo, size: 16),
            label: Text(
              'Undo ${countdown(left)}',
              style: const TextStyle(
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          )
        else if (locked)
          Semantics(
            label: 'Locked',
            child: const SizedBox(
              width: 36,
              child: Icon(
                Icons.lock_outline,
                size: 18,
                color: ZinweColors.muted,
              ),
            ),
          ),
      ],
    );
  }
}

class _PendingMark extends StatelessWidget {
  const _PendingMark();

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Waiting to send',
    child: const Icon(Icons.schedule, size: 14, color: ZinweColors.muted),
  );
}
