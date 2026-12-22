import 'package:flutter/painting.dart';

/// Shadows of the app boards (ink at 50% / 35%, a soft 40 blur pulled in
/// by 16).
abstract final class ZinweShadows {
  /// The undo toast: `0 12px 40px -16px rgba(20,18,16,.5)`.
  static const List<BoxShadow> toast = [
    BoxShadow(
      color: Color(0x80141210),
      offset: Offset(0, 12),
      blurRadius: 40,
      spreadRadius: -16,
    ),
  ];

  /// A bottom sheet: `0 -12px 40px -16px rgba(20,18,16,.35)`.
  static const List<BoxShadow> sheet = [
    BoxShadow(
      color: Color(0x59141210),
      offset: Offset(0, -12),
      blurRadius: 40,
      spreadRadius: -16,
    ),
  ];
}
