/// Spacing and radii from the boards (all in logical pixels).
abstract final class PoolrSpace {
  static const xxs = 4.0;
  static const xs = 6.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const xxl = 24.0;

  /// Horizontal page padding on phone screens.
  static const page = 16.0;

  /// Minimum tap target (WCAG 2.2 and platform guidance).
  static const tap = 44.0;
}

abstract final class PoolrRadius {
  static const sm = 10.0;
  static const md = 12.0;
  static const button = 14.0;
  static const group = 16.0;
  static const card = 18.0;
  static const hero = 20.0;
  static const pill = 999.0;
}
