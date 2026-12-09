import 'package:flutter/painting.dart';

import 'zinwe_colors.dart';

/// Type scale from the Tokens board (size / weight / line height).
///
/// Geist, as on the web. The font files (SIL Open Font License, see
/// `fonts/Geist-OFL.txt`) ship in this package, so every style names the
/// family with `package: 'zinwe_ui'`.
abstract final class ZinweType {
  /// The family as `ThemeData.fontFamily` needs it from outside the package.
  static const String fontFamily = 'packages/zinwe_ui/$family';

  /// The family name declared in this package's pubspec.
  static const String family = 'Geist';

  /// 30/700, page title on large screens.
  static const TextStyle pageTitle = TextStyle(
    fontFamily: family,
    package: 'zinwe_ui',
    fontSize: 30,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.6,
    height: 36 / 30,
    color: ZinweColors.ink,
  );

  /// 26/700, the phone screen title.
  static const TextStyle phoneTitle = TextStyle(
    fontFamily: family,
    package: 'zinwe_ui',
    fontSize: 26,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.52,
    height: 31.2 / 26,
    color: ZinweColors.ink,
  );

  /// 18/700, section heading ("Needs you").
  static const TextStyle heading = TextStyle(
    fontFamily: family,
    package: 'zinwe_ui',
    fontSize: 18,
    fontWeight: FontWeight.w700,
    height: 27 / 18,
    color: ZinweColors.ink,
  );

  /// 14/400, body text.
  static const TextStyle body = TextStyle(
    fontFamily: family,
    package: 'zinwe_ui',
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 21 / 14,
    color: ZinweColors.ink2,
  );

  /// 13/600, form labels.
  static const TextStyle label = TextStyle(
    fontFamily: family,
    package: 'zinwe_ui',
    fontSize: 13,
    fontWeight: FontWeight.w600,
    height: 19.5 / 13,
    color: ZinweColors.ink,
  );

  /// 14/600, button text.
  static const TextStyle button = TextStyle(
    fontFamily: family,
    package: 'zinwe_ui',
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 20 / 14,
  );

  /// 12/400, hints and timestamps.
  static const TextStyle small = TextStyle(
    fontFamily: family,
    package: 'zinwe_ui',
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 18 / 12,
    color: ZinweColors.muted,
  );

  /// 12/400 with even-width digits, for PC names and times.
  static const TextStyle mono = TextStyle(
    fontFamily: family,
    package: 'zinwe_ui',
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 18 / 12,
    color: ZinweColors.ink,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}
