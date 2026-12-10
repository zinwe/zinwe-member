import 'package:material_ui/material_ui.dart';

import '../tokens/zinwe_colors.dart';
import '../tokens/zinwe_spacing.dart';
import '../tokens/zinwe_type.dart';

/// Up to two capital letters from a name ("Kitecrest Digital" → "KD").
String initialsOf(String name) {
  final words = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();
  if (words.isEmpty) return '?';
  final first = words.first.characters.first;
  final second = words.length > 1 ? words[1].characters.first : '';
  return (first + second).toUpperCase();
}

/// A tappable row in a bordered card: initials, a title, an optional
/// subtitle and a chevron. Used for "Which team?" and settings lists.
class ZinweChoiceRow extends StatelessWidget {
  const ZinweChoiceRow({
    required this.title,
    required this.onTap,
    this.subtitle,
    this.leading,
    this.showInitials = true,
    this.trailing,
    this.card = true,
    super.key,
  });

  /// Draw its own bordered card. False for rows stacked in one card.
  final bool card;

  final String title;
  final String? subtitle;
  final VoidCallback? onTap;

  /// Replaces the initials circle.
  final Widget? leading;
  final bool showInitials;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final subtitle = this.subtitle;
    final leading =
        this.leading ??
        (showInitials
            ? CircleAvatar(
                radius: 18,
                backgroundColor: ZinweColors.surface2,
                child: Text(
                  initialsOf(title),
                  style: ZinweType.label.copyWith(color: ZinweColors.ink),
                ),
              )
            : null);
    final row = Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: ZinweSpacing.touchTarget,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: ZinweSpacing.x4,
              vertical: ZinweSpacing.x3,
            ),
            child: Row(
              children: [
                if (leading != null) ...[
                  leading,
                  const SizedBox(width: ZinweSpacing.x3),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: ZinweType.label.copyWith(fontSize: 14),
                      ),
                      if (subtitle != null)
                        Text(subtitle, style: ZinweType.small),
                    ],
                  ),
                ),
                trailing ??
                    const Icon(Icons.chevron_right, color: ZinweColors.muted),
              ],
            ),
          ),
        ),
      ),
    );
    return card ? Card(clipBehavior: Clip.antiAlias, child: row) : row;
  }
}
