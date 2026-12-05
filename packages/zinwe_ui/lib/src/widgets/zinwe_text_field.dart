import 'package:material_ui/material_ui.dart';

import '../tokens/zinwe_spacing.dart';
import '../tokens/zinwe_type.dart';

/// A text field with its label above it, as on the boards.
class ZinweTextField extends StatelessWidget {
  const ZinweTextField({
    required this.label,
    this.controller,
    this.hint,
    this.errorText,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.onChanged,
    this.onSubmitted,
    this.enabled = true,
    this.autofocus = false,
    super.key,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;

  /// Shown under the field in red; null hides it.
  final String? errorText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool enabled;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // The field carries the label for screen readers.
        ExcludeSemantics(child: Text(label, style: ZinweType.label)),
        const SizedBox(height: ZinweSpacing.x2 - 2),
        Semantics(
          label: label,
          child: TextField(
            controller: controller,
            enabled: enabled,
            autofocus: autofocus,
            keyboardType: keyboardType,
            textInputAction: textInputAction,
            autofillHints: autofillHints,
            onChanged: onChanged,
            onSubmitted: onSubmitted,
            style: ZinweType.body.copyWith(
              color: Theme.of(context).colorScheme.onSurface,
            ),
            decoration: InputDecoration(hintText: hint, errorText: errorText),
          ),
        ),
      ],
    );
  }
}
