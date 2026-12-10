import 'package:material_ui/material_ui.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

/// The mark and the name above the sign-in steps.
class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(ZinweRadii.button),
          child: Image.asset(
            'assets/brand/zinwe-mark.png',
            width: 40,
            height: 40,
            excludeFromSemantics: true,
          ),
        ),
        const SizedBox(width: ZinweSpacing.x3),
        Text('Zinwe', style: ZinweType.phoneTitle.copyWith(fontSize: 22)),
      ],
    );
  }
}
