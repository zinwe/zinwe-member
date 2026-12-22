import 'package:material_ui/material_ui.dart';

import '../tokens/zinwe_colors.dart';
import '../tokens/zinwe_shadows.dart';
import '../tokens/zinwe_spacing.dart';
import '../tokens/zinwe_type.dart';

/// The phone bottom sheet of the app AddTask board: white, 20 top corners,
/// a 40×4 handle, the title 20/700 with a grey round Close, a line under
/// the head, the body padded 16 20 20.
class ZinweSheet extends StatelessWidget {
  const ZinweSheet({
    required this.title,
    required this.child,
    this.onClose,
    this.footer,
    super.key,
  });

  final String title;
  final Widget child;

  /// Close button; null pops the route.
  final VoidCallback? onClose;

  /// Pinned under the body (the sheet's main button).
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final footer = this.footer;
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: title,
      explicitChildNodes: true,
      child: Material(
        color: ZinweColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(ZinweRadii.sheetTop),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DecoratedBox(
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: ZinweColors.line)),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 12, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ExcludeSemantics(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: ZinweColors.lineStrong,
                          borderRadius: BorderRadius.circular(ZinweRadii.pill),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Semantics(
                            header: true,
                            child: Text(title, style: ZinweType.sheetTitle),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close',
                          onPressed:
                              onClose ?? () => Navigator.of(context).maybePop(),
                          style: IconButton.styleFrom(
                            backgroundColor: ZinweColors.surface2,
                            foregroundColor: ZinweColors.ink,
                            fixedSize: const Size.square(
                              ZinweSpacing.touchTarget,
                            ),
                          ),
                          icon: const Icon(Icons.close, size: 20),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: child,
              ),
            ),
            if (footer != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: footer,
              ),
          ],
        ),
      ),
    );
  }
}

/// Opens a [ZinweSheet] over a 45% ink scrim. The sheet rises above the
/// keyboard and can be dragged down.
Future<T?> showZinweSheet<T>({
  required BuildContext context,
  required String title,
  required WidgetBuilder builder,
  Widget? footer,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  barrierColor: ZinweColors.scrim,
  backgroundColor: Colors.transparent,
  elevation: 0,
  builder: (context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(ZinweRadii.sheetTop),
        ),
        boxShadow: ZinweShadows.sheet,
      ),
      child: ZinweSheet(title: title, footer: footer, child: builder(context)),
    ),
  ),
);
