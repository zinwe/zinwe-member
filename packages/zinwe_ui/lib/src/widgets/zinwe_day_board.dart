import 'package:material_ui/material_ui.dart';

import '../tokens/zinwe_colors.dart';
import '../tokens/zinwe_spacing.dart';
import '../tokens/zinwe_type.dart';
import 'zinwe_chat_bubble.dart' show ZinweAvatar;

/// One checklist item on TaskOpen (MB10b, L43 wording): the tick, the
/// item, and under it who ticked it and when ("You · 11:05 AM"), or
/// "Your turn" on the item this member may tick next.
class ZinweChecklistRow extends StatelessWidget {
  const ZinweChecklistRow({
    required this.title,
    this.done = false,
    this.meta,
    this.yourTurn = false,
    this.onTap,
    super.key,
  });

  final String title;
  final bool done;

  /// "You · 11:05 AM", "Asha · Mon 4:10 PM".
  final String? meta;
  final bool yourTurn;

  /// Null: it can't be ticked by this member now.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final meta = this.meta;
    final state = done ? 'done' : (yourTurn ? 'your turn' : 'not done');
    return Semantics(
      checked: done,
      enabled: onTap != null,
      button: onTap != null,
      label: '$title, $state${meta == null ? '' : ', $meta'}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(ZinweRadii.control),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: ZinweSpacing.touchTarget,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 22,
                  height: 22,
                  margin: const EdgeInsets.only(top: 1),
                  decoration: BoxDecoration(
                    color: done ? ZinweColors.ok : ZinweColors.surface,
                    shape: BoxShape.circle,
                    border: done
                        ? null
                        : Border.all(
                            color: yourTurn
                                ? ZinweColors.accent
                                : ZinweColors.lineStrong,
                            width: 1.5,
                          ),
                  ),
                  child: done
                      ? const Icon(
                          Icons.check,
                          size: 14,
                          color: ZinweColors.surface,
                        )
                      : null,
                ),
                const SizedBox(width: ZinweSpacing.x3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: done
                            ? ZinweType.body.copyWith(color: ZinweColors.muted)
                            : ZinweType.body,
                      ),
                      if (yourTurn && !done)
                        Text(
                          'Your turn',
                          style: ZinweType.small.copyWith(
                            color: ZinweColors.accentText,
                            fontWeight: FontWeight.w600,
                          ),
                        )
                      else if (meta != null)
                        Text(meta, style: ZinweType.small),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A Day board lane (biz boards dayboard*): Today / Next / Done.
@immutable
final class ZinweLane {
  const ZinweLane(this.label, this.count);

  final String label;
  final int count;
}

/// The lane tabs over the Day board. While a tile is held ([dropping]),
/// every lane gets a dashed orange outline and a tap drops it there.
class ZinweLaneTabs extends StatelessWidget {
  const ZinweLaneTabs({
    required this.lanes,
    required this.selected,
    this.onSelect,
    this.dropping = false,
    super.key,
  });

  final List<ZinweLane> lanes;
  final int selected;
  final ValueChanged<int>? onSelect;
  final bool dropping;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: ZinweColors.surface2,
      borderRadius: BorderRadius.circular(ZinweRadii.button),
    ),
    child: Row(
      children: [
        for (var i = 0; i < lanes.length; i++)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(left: i == 0 ? 0 : 3),
              child: _tab(i),
            ),
          ),
      ],
    ),
  );

  Widget _tab(int i) {
    final lane = lanes[i];
    final on = i == selected && !dropping;
    final label = '${lane.label} ${lane.count}';
    final tab = Container(
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: on ? ZinweColors.surface : Colors.transparent,
        borderRadius: BorderRadius.circular(ZinweRadii.control),
        boxShadow: on
            ? const [
                BoxShadow(
                  color: Color(0x14000000),
                  blurRadius: 2,
                  offset: Offset(0, 1),
                ),
              ]
            : null,
      ),
      child: Text(
        label,
        style: ZinweType.pill.copyWith(
          color: on || dropping ? ZinweColors.ink : ZinweColors.muted,
        ),
      ),
    );
    return Semantics(
      button: true,
      selected: i == selected,
      label: dropping ? 'Drop on ${lane.label}' : label,
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('lane-$i'),
        onTap: onSelect == null ? null : () => onSelect!(i),
        borderRadius: BorderRadius.circular(ZinweRadii.control),
        child: dropping
            ? CustomPaint(
                foregroundPainter: const _DashedOutline(ZinweColors.accent),
                child: tab,
              )
            : tab,
      ),
    );
  }
}

class _DashedOutline extends CustomPainter {
  const _DashedOutline(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(ZinweRadii.control),
        ),
      );
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 8) {
        canvas.drawPath(metric.extractPath(d, d + 4), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedOutline old) => old.color != color;
}

/// One Day board tile: the due label in mono ("Today 5:00 PM", red "Late ·
/// Wed"), a status dot, the title, and the person with their status line
/// ("Waiting for your OK", "Step 2 of 3").
class ZinweDayTile extends StatelessWidget {
  const ZinweDayTile({
    required this.due,
    required this.title,
    required this.status,
    this.late = false,
    this.dot = ZinweColors.faint,
    this.initials,
    this.held = false,
    this.onTap,
    this.onLongPress,
    super.key,
  });

  final String due;
  final String title;
  final String status;
  final bool late;
  final Color dot;
  final String? initials;

  /// This tile is the one being moved.
  final bool held;
  final VoidCallback? onTap;

  /// Hold to move (L37); the Move menu is the other way.
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final initials = this.initials;
    return Semantics(
      button: true,
      label: '$title, $due, $status',
      hint: 'Hold to move',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(ZinweRadii.card),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 120),
          opacity: held ? 0.55 : 1,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: ZinweColors.surface,
              border: Border.all(
                color: held ? ZinweColors.accent : ZinweColors.line,
                width: held ? 1.5 : 1,
              ),
              borderRadius: BorderRadius.circular(ZinweRadii.card),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        due,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ZinweType.mono.copyWith(
                          color: late ? ZinweColors.danger : ZinweColors.muted,
                          fontWeight: late ? FontWeight.w600 : null,
                        ),
                      ),
                    ),
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: dot,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: ZinweType.label.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: ZinweSpacing.x2),
                Row(
                  children: [
                    if (initials != null) ...[
                      ZinweAvatar(initials: initials, size: 22),
                      const SizedBox(width: 6),
                    ],
                    Expanded(
                      child: Text(
                        status,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: ZinweType.small,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
