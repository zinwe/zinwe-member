import 'package:flutter/painting.dart';

import 'zinwe_colors.dart';

/// Type scale from the Tokens board (size / weight / line height).
///
/// The web uses Geist. TODO(A1): bundle the Geist font files (OFL) in this
/// package and set `ThemeData.fontFamily` in `ZinweTheme`; until then the
/// platform font (Roboto) is used with the same sizes.
abstract final class ZinweType {
  /// 30/700, page title on large screens.
  static const TextStyle pageTitle = TextStyle(
    fontSize: 30,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.6,
    height: 36 / 30,
    color: ZinweColors.ink,
  );

  /// 26/700, the phone screen title.
  static const TextStyle phoneTitle = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.52,
    height: 31.2 / 26,
    color: ZinweColors.ink,
  );

  /// 18/700, section heading ("Needs you").
  static const TextStyle heading = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    height: 27 / 18,
    color: ZinweColors.ink,
  );

  /// 14/400, body text.
  static const TextStyle body = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 21 / 14,
    color: ZinweColors.ink2,
  );

  /// 13/600, form labels.
  static const TextStyle label = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    height: 19.5 / 13,
    color: ZinweColors.ink,
  );

  /// 14/600, button text.
  static const TextStyle button = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 20 / 14,
  );

  /// 12/400, hints and timestamps.
  static const TextStyle small = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 18 / 12,
    color: ZinweColors.muted,
  );

  /// 12/400 with even-width digits, for PC names and times.
  static const TextStyle mono = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 18 / 12,
    color: ZinweColors.ink,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}
