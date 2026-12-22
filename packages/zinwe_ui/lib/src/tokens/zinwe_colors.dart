import 'package:flutter/painting.dart';

/// Zinwe colours: the same values as zinwe-frontend/src/styles/palette.css
/// and the Tokens board (`_v2/boards/work/Tokens.dc.html`).
///
/// Black, grey and orange. Orange is for set-up, "needs you" badges and focus,
/// never for ordinary primary buttons (those are [ink]).
abstract final class ZinweColors {
  /// Text and primary buttons.
  static const Color ink = Color(0xFF141210);

  /// Body text.
  static const Color ink2 = Color(0xFF404040);

  /// Hints, timestamps, secondary text.
  static const Color muted = Color(0xFF6B6B6B);

  /// Page and card background.
  static const Color surface = Color(0xFFFFFFFF);

  /// Hovers, wells, disabled buttons.
  static const Color surface2 = Color(0xFFF5F5F5);

  /// Card and divider borders.
  static const Color line = Color(0xFFE5E5E5);

  /// Input and secondary-button borders.
  static const Color lineStrong = Color(0xFFD4D4D4);

  /// Brand accent: focus rings, "needs you" badges, set-up buttons.
  static const Color accent = Color(0xFFF26A0A);

  /// The logo orange.
  static const Color brand = Color(0xFFFD6D02);

  /// Active row, "needs a look" background.
  static const Color accentTint = Color(0xFFFDEBDC);

  /// Links and orange text on white (contrast >= 4.5:1).
  static const Color accentText = Color(0xFFA84505);

  /// Status "OK" text and background.
  static const Color ok = Color(0xFF17663F);
  static const Color okTint = Color(0xFFE3F4EA);

  /// Status "needs a look" text (on [accentTint]).
  static const Color warn = Color(0xFF8A3A04);

  /// Status "danger" text and background.
  static const Color danger = Color(0xFFC0331C);
  static const Color dangerTint = Color(0xFFFCE8E4);

  /// Empty checkboxes and the dot between toast words (app boards).
  static const Color faint = Color(0xFFA3A3A3);

  /// A done task card (app Tasks board).
  static const Color doneSurface = Color(0xFFFAFAFA);

  /// "Undo" on the dark toast (app Tasks board).
  static const Color accentOnInk = Color(0xFFF8B585);

  /// Behind a sheet: ink at 45% (app AddTask board).
  static const Color scrim = Color(0x73141210);
}
