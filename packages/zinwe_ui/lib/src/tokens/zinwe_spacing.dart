/// Spacing steps: 4 · 8 · 12 · 16 · 20 · 24 · 32 · 40 (Tokens board).
abstract final class ZinweSpacing {
  static const double x1 = 4;
  static const double x2 = 8;
  static const double x3 = 12;
  static const double x4 = 16;
  static const double x5 = 20;
  static const double x6 = 24;
  static const double x8 = 32;
  static const double x10 = 40;

  /// Phone screen side padding.
  static const double screen = x5;

  /// Card padding (20–24 on the boards).
  static const double card = x5;

  /// Minimum touch target on a phone.
  static const double touchTarget = 44;
}

/// Corner radii (Tokens board).
abstract final class ZinweRadii {
  /// App controls: chips, small inputs.
  static const double control = 8;

  /// Buttons, rows, text fields.
  static const double button = 10;

  /// App cards.
  static const double card = 12;

  /// Web cards and sheets.
  static const double sheet = 16;

  /// Pills and avatars.
  static const double pill = 999;

  /// The dark toast (app boards).
  static const double toast = 12;

  /// Chat bubbles and app task cards; the tail corner is [bubbleTail].
  static const double bubble = 16;
  static const double bubbleTail = 4;

  /// The top corners of a phone bottom sheet.
  static const double sheetTop = 20;
}
