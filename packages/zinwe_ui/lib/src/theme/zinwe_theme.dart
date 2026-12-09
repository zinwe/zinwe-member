import 'package:material_ui/material_ui.dart';

import '../tokens/zinwe_colors.dart';
import '../tokens/zinwe_spacing.dart';
import '../tokens/zinwe_type.dart';

/// The Zinwe Material theme built from the tokens.
///
/// Only a light theme exists: there are no dark boards yet. A dark theme is
/// added here when Khushi draws one, never inside an app.
abstract final class ZinweTheme {
  static const ColorScheme lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: ZinweColors.ink,
    onPrimary: ZinweColors.surface,
    secondary: ZinweColors.accent,
    onSecondary: ZinweColors.ink,
    tertiary: ZinweColors.accentText,
    onTertiary: ZinweColors.surface,
    error: ZinweColors.danger,
    onError: ZinweColors.surface,
    errorContainer: ZinweColors.dangerTint,
    onErrorContainer: ZinweColors.danger,
    surface: ZinweColors.surface,
    onSurface: ZinweColors.ink,
    onSurfaceVariant: ZinweColors.muted,
    surfaceContainerHighest: ZinweColors.surface2,
    surfaceContainerHigh: ZinweColors.surface2,
    surfaceContainer: ZinweColors.surface2,
    surfaceContainerLow: ZinweColors.surface,
    surfaceContainerLowest: ZinweColors.surface,
    outline: ZinweColors.lineStrong,
    outlineVariant: ZinweColors.line,
    surfaceTint: Colors.transparent,
  );

  static ThemeData light() {
    const scheme = lightScheme;
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(ZinweRadii.button),
    );
    const buttonSize = Size(64, ZinweSpacing.touchTarget);
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(ZinweRadii.button),
          borderSide: BorderSide(color: color, width: width),
        );

    return ThemeData(
      fontFamily: ZinweType.fontFamily,
      colorScheme: scheme,
      scaffoldBackgroundColor: ZinweColors.surface,
      textTheme: const TextTheme(
        displaySmall: ZinweType.pageTitle,
        headlineMedium: ZinweType.phoneTitle,
        titleLarge: ZinweType.heading,
        titleMedium: ZinweType.heading,
        bodyLarge: ZinweType.body,
        bodyMedium: ZinweType.body,
        bodySmall: ZinweType.small,
        labelLarge: ZinweType.button,
        labelMedium: ZinweType.label,
        labelSmall: ZinweType.small,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: ZinweColors.surface,
        foregroundColor: ZinweColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: ZinweType.heading,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: ZinweColors.ink,
          foregroundColor: ZinweColors.surface,
          disabledBackgroundColor: ZinweColors.surface2,
          disabledForegroundColor: ZinweColors.muted,
          minimumSize: buttonSize,
          shape: buttonShape,
          textStyle: ZinweType.button,
          padding: const EdgeInsets.symmetric(horizontal: 18),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ZinweColors.ink,
          side: const BorderSide(color: ZinweColors.lineStrong),
          minimumSize: buttonSize,
          shape: buttonShape,
          textStyle: ZinweType.button.copyWith(fontWeight: FontWeight.w400),
          padding: const EdgeInsets.symmetric(horizontal: 18),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: ZinweColors.accentText,
          minimumSize: buttonSize,
          shape: buttonShape,
          textStyle: ZinweType.button,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        isDense: true,
        filled: true,
        fillColor: ZinweColors.surface,
        hintStyle: ZinweType.body.copyWith(color: ZinweColors.muted),
        errorStyle: ZinweType.small.copyWith(color: ZinweColors.danger),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: ZinweSpacing.x3,
          vertical: ZinweSpacing.x3,
        ),
        border: border(ZinweColors.lineStrong),
        enabledBorder: border(ZinweColors.lineStrong),
        focusedBorder: border(ZinweColors.accent, 2),
        errorBorder: border(ZinweColors.danger),
        focusedErrorBorder: border(ZinweColors.danger, 2),
        disabledBorder: border(ZinweColors.line),
      ),
      cardTheme: CardThemeData(
        color: ZinweColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ZinweRadii.card),
          side: const BorderSide(color: ZinweColors.line),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: ZinweColors.line,
        thickness: 1,
        space: 1,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: ZinweColors.accent,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: ZinweColors.ink,
        contentTextStyle: ZinweType.body.copyWith(color: ZinweColors.surface),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ZinweRadii.button),
        ),
      ),
    );
  }
}
