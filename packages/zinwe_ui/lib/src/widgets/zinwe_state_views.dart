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
    this.primaryAction = false,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Color iconColor;
  final Color iconBackground;

  /// The action as the orange set-up button of the app boards (an empty
  /// list's "New task"), not an outlined one.
  final bool primaryAction;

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
              child: SizedBox.square(
                dimension: 64,
                child: Icon(icon, size: 28, color: iconColor),
              ),
            ),
            const SizedBox(height: ZinweSpacing.x3),
            Text(title, style: ZinweType.heading, textAlign: TextAlign.center),
            if (message != null) ...[
              const SizedBox(height: ZinweSpacing.x3),
              Text(message, style: ZinweType.body, textAlign: TextAlign.center),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: ZinweSpacing.x3),
              if (primaryAction)
                FilledButton(
                  onPressed: onAction,
                  style: FilledButton.styleFrom(
                    backgroundColor: ZinweColors.accent,
                    foregroundColor: ZinweColors.ink,
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    textStyle: ZinweType.button.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: Text(actionLabel),
                )
              else
                OutlinedButton(onPressed: onAction, child: Text(actionLabel)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Nothing to show yet (app Tasks board): an orange-tint circle, the
/// title, one line of help, and the orange set-up button.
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
    iconColor: ZinweColors.warn,
    iconBackground: ZinweColors.accentTint,
    primaryAction: true,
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

/// A thin line over a list while the phone is offline: what you see is the
/// copy on this phone, and changes send when the network is back
/// (specs/v20.md §6.4). Same look as the muted-chat note on ChatThread.
class ZinweOfflineBanner extends StatelessWidget {
  const ZinweOfflineBanner({
    this.message = "You're offline. Changes send when you're back.",
    this.waiting = 0,
    this.onRetry,
    super.key,
  });

  final String message;

  /// Changes in the outbox: "· 2 waiting".
  final int waiting;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final text = waiting > 0 ? '$message · $waiting waiting' : message;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        color: ZinweColors.surface2,
        constraints: const BoxConstraints(minHeight: ZinweSpacing.touchTarget),
        padding: const EdgeInsets.fromLTRB(16, 4, 6, 4),
        child: Row(
          children: [
            const ExcludeSemantics(
              child: Icon(
                Icons.cloud_off_outlined,
                size: 16,
                color: ZinweColors.ink2,
              ),
            ),
            const SizedBox(width: ZinweSpacing.x2),
            Expanded(
              child: Text(
                text,
                style: ZinweType.body.copyWith(fontSize: 13, height: 18 / 13),
              ),
            ),
            if (onRetry != null)
              TextButton(
                onPressed: onRetry,
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, ZinweSpacing.touchTarget),
                  foregroundColor: ZinweColors.ink,
                ),
                child: const Text('Retry'),
              ),
          ],
        ),
      ),
    );
  }
}
