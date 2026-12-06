import 'package:flutter/painting.dart';

import 'colors.dart';

/// Type styles from the boards. Bricolage Grotesque for headings and
/// prices, DM Sans for everything else.
abstract final class PoolrType {
  static const _pkg = 'poolr_ui';
  static const display = 'Bricolage Grotesque';
  static const body = 'DM Sans';

  static const TextStyle _d = TextStyle(
    package: _pkg,
    fontFamily: display,
    color: PoolrColors.navy,
    fontWeight: FontWeight.w800,
  );
  static const TextStyle _b = TextStyle(
    package: _pkg,
    fontFamily: body,
    color: PoolrColors.navy,
    fontWeight: FontWeight.w400,
  );

  /// Welcome headline (32).
  static final hero = _d.copyWith(fontSize: 32, height: 1.1);

  /// Home greeting and onboarding titles (26-28).
  static final title = _d.copyWith(fontSize: 28, height: 1.1, letterSpacing: -0.5);

  /// Screen title next to a back button (24).
  static final screenTitle = _d.copyWith(fontSize: 24, height: 1.15);

  /// Pool page title (22).
  static final heading = _d.copyWith(fontSize: 22, height: 1.15);

  /// Section heading such as "Pools filling now" (19).
  static final section = _d.copyWith(fontSize: 19, fontWeight: FontWeight.w700);

  /// Card heading such as "The terms, up front" (17).
  static final cardTitle = _d.copyWith(fontSize: 17, fontWeight: FontWeight.w700);

  /// Large price on the deal page (36).
  static final priceXl = _d.copyWith(fontSize: 36, height: 1);

  /// Price on a deal card (26).
  static final priceLg = _d.copyWith(fontSize: 26, height: 1);

  static final bodyLg = _b.copyWith(fontSize: 16);
  static final bodyMd = _b.copyWith(fontSize: 15);
  static final bodySm = _b.copyWith(fontSize: 14);
  static final caption = _b.copyWith(fontSize: 13, color: PoolrColors.slate);
  static final small = _b.copyWith(fontSize: 12, color: PoolrColors.slate);

  /// Uppercase group label above a settings list.
  static final label = _b.copyWith(
    fontSize: 12,
    fontWeight: FontWeight.w700,
    color: PoolrColors.slate,
    letterSpacing: 0.6,
  );

  static final strong = _b.copyWith(fontWeight: FontWeight.w700);
  static final medium = _b.copyWith(fontWeight: FontWeight.w500);
}
