import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens/zinwe_spacing.dart';
import '../tokens/zinwe_type.dart';

/// The 6-digit sign-in code: digits only, wide spacing, the phone's
/// one-time-code autofill, and [onCompleted] once all digits are in.
class ZinweCodeField extends StatelessWidget {
  const ZinweCodeField({
    required this.controller,
    this.label = 'Code',
    this.length = 6,
    this.errorText,
    this.onCompleted,
    this.enabled = true,
    this.autofocus = true,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final int length;
  final String? errorText;
  final ValueChanged<String>? onCompleted;
  final bool enabled;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(child: Text(label, style: ZinweType.label)),
        const SizedBox(height: ZinweSpacing.x2 - 2),
        Semantics(
          label: label,
          child: TextField(
            controller: controller,
            enabled: enabled,
            autofocus: autofocus,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(length),
            ],
            onChanged: (value) {
              if (value.length == length) onCompleted?.call(value);
            },
            textAlign: TextAlign.center,
            style: ZinweType.heading.copyWith(
              letterSpacing: 10,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            decoration: InputDecoration(
              hintText: '•' * length,
              errorText: errorText,
              errorMaxLines: 3,
            ),
          ),
        ),
      ],
    );
  }
}
