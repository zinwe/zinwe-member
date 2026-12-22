import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../tokens/zinwe_colors.dart';
import '../tokens/zinwe_shadows.dart';
import '../tokens/zinwe_spacing.dart';
import '../tokens/zinwe_type.dart';

/// The dark undo toast of the app boards (DECISIONS L2): a tick, the
/// action's own word, a grey dot and an underlined orange "Undo":
/// "Done · Undo", "Approved · Undo", "Reopened · Undo".
class ZinweUndoToast extends StatelessWidget {
  const ZinweUndoToast({required this.word, this.onUndo, super.key});

  /// "Done", "Approved", "Reopened".
  final String word;
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    container: true,
    child: Container(
      height: 52,
      padding: const EdgeInsets.fromLTRB(16, 0, 6, 0),
      decoration: BoxDecoration(
        color: ZinweColors.ink,
        borderRadius: BorderRadius.circular(ZinweRadii.toast),
        boxShadow: ZinweShadows.toast,
      ),
      child: Row(
        children: [
          const ExcludeSemantics(
            child: Icon(Icons.check, size: 18, color: ZinweColors.surface),
          ),
          const SizedBox(width: ZinweSpacing.x2),
          Text(word, style: ZinweType.toast),
          if (onUndo != null) ...[
            const SizedBox(width: ZinweSpacing.x2),
            ExcludeSemantics(
              child: Text(
                '·',
                style: ZinweType.toast.copyWith(
                  color: ZinweColors.faint,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
            TextButton(
              onPressed: onUndo,
              style: TextButton.styleFrom(
                minimumSize: const Size(0, ZinweSpacing.touchTarget),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                foregroundColor: ZinweColors.accentOnInk,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(ZinweRadii.control),
                ),
                textStyle: ZinweType.toast.copyWith(
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.underline,
                  decorationColor: ZinweColors.accentOnInk,
                ),
              ),
              child: const Text('Undo'),
            ),
          ],
          const Spacer(),
        ],
      ),
    ),
  );
}

/// Shows a [ZinweUndoToast] above the bottom bar (16 from the sides, 76
/// from the bottom) for [duration] (3 s on the boards). Tapping Undo hides
/// it and calls [onUndo]. A new toast replaces the one showing. Returns a
/// function that hides it early.
VoidCallback showZinweUndoToast(
  BuildContext context, {
  required String word,
  VoidCallback? onUndo,
  Duration duration = const Duration(seconds: 3),
  double bottom = 76,
}) {
  _current?.call();
  final overlay = Overlay.of(context);
  late final OverlayEntry entry;
  Timer? timer;
  var shown = true;
  void hide() {
    if (!shown) return;
    shown = false;
    timer?.cancel();
    entry.remove();
    if (_current == hide) _current = null;
  }

  entry = OverlayEntry(
    builder: (context) => Positioned(
      left: 16,
      right: 16,
      bottom: bottom + MediaQuery.paddingOf(context).bottom,
      child: Material(
        type: MaterialType.transparency,
        child: ZinweUndoToast(
          word: word,
          onUndo: onUndo == null
              ? null
              : () {
                  hide();
                  onUndo();
                },
        ),
      ),
    ),
  );
  overlay.insert(entry);
  timer = Timer(duration, hide);
  _current = hide;
  return hide;
}

VoidCallback? _current;
