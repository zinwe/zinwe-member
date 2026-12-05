import 'package:material_ui/material_ui.dart';

import '../tokens/zinwe_colors.dart';
import '../tokens/zinwe_spacing.dart';
import '../tokens/zinwe_type.dart';

/// The shared layout for empty, error and offline states: an icon in a soft
/// circle, a title, one line of help, and an optional action.
class ZinweStateView extends StatelessWidget {
  const ZinweStateView({
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
    this.iconColor = ZinweColors.ink2,
    this.iconBackground = ZinweColors.surface2,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Color iconColor;
  final Color iconBackground;

  @override
  Widget build(BuildContext context) {
    final message = this.message;
    final actionLabel = this.actionLabel;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(ZinweSpacing.x6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: iconBackground,
                shape: BoxShape.circle,
              ),
              child: Padding(
                padding: const EdgeInsets.all(ZinweSpacing.x4),
                child: Icon(icon, size: 28, color: iconColor),
              ),
            ),
            const SizedBox(height: ZinweSpacing.x4),
            Text(title, style: ZinweType.heading, textAlign: TextAlign.center),
            if (message != null) ...[
              const SizedBox(height: ZinweSpacing.x1),
              Text(message, style: ZinweType.body, textAlign: TextAlign.center),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: ZinweSpacing.x5),
              OutlinedButton(onPressed: onAction, child: Text(actionLabel)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Nothing to show yet.
class ZinweEmptyState extends StatelessWidget {
  const ZinweEmptyState({
    required this.title,
    this.message,
    this.icon = Icons.inbox_outlined,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String title;
  final String? message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => ZinweStateView(
    icon: icon,
    title: title,
    message: message,
    actionLabel: actionLabel,
    onAction: onAction,
  );
}

/// Waiting for the first answer.
class ZinweLoadingState extends StatelessWidget {
  const ZinweLoadingState({this.message, super.key});

  final String? message;

  @override
  Widget build(BuildContext context) {
    final message = this.message;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox.square(
            dimension: 28,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
          if (message != null) ...[
            const SizedBox(height: ZinweSpacing.x3),
            Text(message, style: ZinweType.body),
          ],
        ],
      ),
    );
  }
}

/// The request failed for a reason other than being offline.
class ZinweErrorState extends StatelessWidget {
  const ZinweErrorState({
    this.title = 'Something went wrong',
    this.message = 'Please try again in a moment.',
    this.onRetry,
    super.key,
  });

  final String title;
  final String? message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => ZinweStateView(
    icon: Icons.error_outline,
    iconColor: ZinweColors.danger,
    iconBackground: ZinweColors.dangerTint,
    title: title,
    message: message,
    actionLabel: 'Try again',
    onAction: onRetry,
  );
}

/// No connection. Shown instead of an error when the phone is offline.
class ZinweOfflineState extends StatelessWidget {
  const ZinweOfflineState({
    this.title = "You're offline",
    this.message = "Check your connection. We'll load this when you're back.",
    this.onRetry,
    super.key,
  });

  final String title;
  final String? message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => ZinweStateView(
    icon: Icons.cloud_off_outlined,
    title: title,
    message: message,
    actionLabel: 'Try again',
    onAction: onRetry,
  );
}
