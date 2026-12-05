import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

void main() {
  test('tokens keep the house values', () {
    expect(ZinweColors.accent, const Color(0xFFF26A0A));
    expect(ZinweColors.ink, const Color(0xFF141210));
    expect(ZinweRadii.button, 10);
    expect(ZinweSpacing.touchTarget, 44);
    expect(ZinweType.phoneTitle.fontSize, 26);
    expect(
      ZinweType.body.height! * ZinweType.body.fontSize!,
      closeTo(21, 1e-9),
    );
  });

  test('light theme maps the tokens', () {
    final theme = ZinweTheme.light();
    expect(theme.colorScheme.primary, ZinweColors.ink);
    expect(theme.colorScheme.secondary, ZinweColors.accent);
    expect(theme.colorScheme.error, ZinweColors.danger);
    expect(theme.scaffoldBackgroundColor, ZinweColors.surface);
    expect(theme.textTheme.headlineMedium?.fontSize, 26);
    expect(theme.textTheme.bodyMedium?.color, ZinweColors.ink2);

    final focused = theme.inputDecorationTheme.focusedBorder;
    expect(focused?.borderSide.color, ZinweColors.accent);
  });

  test('ink on white and accent text on white pass 4.5:1', () {
    double contrast(Color a, Color b) {
      final la = a.computeLuminance();
      final lb = b.computeLuminance();
      final hi = la > lb ? la : lb;
      final lo = la > lb ? lb : la;
      return (hi + 0.05) / (lo + 0.05);
    }

    expect(contrast(ZinweColors.ink, ZinweColors.surface), greaterThan(4.5));
    expect(contrast(ZinweColors.muted, ZinweColors.surface), greaterThan(4.5));
    expect(
      contrast(ZinweColors.accentText, ZinweColors.surface),
      greaterThan(4.5),
    );
    expect(
      contrast(ZinweColors.danger, ZinweColors.dangerTint),
      greaterThan(4.5),
    );
  });
}
