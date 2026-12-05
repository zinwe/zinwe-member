import 'package:material_ui/material_ui.dart';

import '../tokens/zinwe_colors.dart';

/// The one primary action on a screen: ink background, white text, 44 tall.
///
/// [onPressed] null disables it. [loading] shows a spinner, keeps the label
/// for screen readers and ignores taps, so a request is never sent twice.
class ZinwePrimaryButton extends StatelessWidget {
  const ZinwePrimaryButton({
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.expand = true,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  /// Fill the available width (the phone default).
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final button = FilledButton(
      onPressed: loading ? null : onPressed,
      child: loading
          ? Semantics(
              label: label,
              child: const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: ZinweColors.muted,
                ),
              ),
            )
          : Text(label),
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}
