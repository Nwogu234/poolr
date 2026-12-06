import 'package:flutter/painting.dart';

/// Every colour used by the locked Poolr UI canvas.
///
/// The first three groups come from the "Colour scheme" board. The
/// supporting shades are the exact values the boards use for borders,
/// secondary text and states. Do not add a colour here that is not on a
/// board: list it in docs/frontend/design-questions.md for approval instead.
abstract final class PoolrColors {
  // Brand
  /// Poolr blue: buttons, links, selected tabs, the logo.
  static const blue = Color(0xFF184CB1);

  /// Deep blue: pressed and hover states.
  static const deepBlue = Color(0xFF0F3683);

  /// Navy: headings and main text.
  static const navy = Color(0xFF0E1B3D);

  /// Light blue: soft panels, highlights, selected cards.
  static const lightBlue = Color(0xFFEAF0FB);

  // Neutrals
  static const white = Color(0xFFFFFFFF);

  /// Mist: page backgrounds behind cards.
  static const mist = Color(0xFFF4F6FB);

  /// Line: borders and dividers around cards.
  static const line = Color(0xFFE3E8F2);

  /// Slate: secondary text and labels.
  static const slate = Color(0xFF5B6680);

  // Meaning (only used to tell you something)
  /// Green: saved money, success, Outstanding.
  static const green = Color(0xFF0B6B3A);

  /// Amber: needs attention, waiting, Requires improvement.
  static const amber = Color(0xFF9A4A06);

  /// Red: problems, overdue, Inadequate.
  static const red = Color(0xFFA11B1B);

  // Supporting shades used on the boards
  /// Borders of inputs, chips and square icon buttons.
  static const field = Color(0xFFD6DDEB);

  /// Body text inside cards and lists.
  static const ink = Color(0xFF26324F);

  /// Hairline between rows inside a card.
  static const divider = Color(0xFFEEF1F7);

  /// Dashed outline of an open seat.
  static const seatOpen = Color(0xFF9AA6BF);

  /// Tertiary text (fine print under buttons, portal table headers).
  static const faint = Color(0xFF8F9BB8);

  /// Secondary text on Poolr blue.
  static const onBlueMuted = Color(0xFFC9D6F2);

  /// Secondary text on navy.
  static const onNavyMuted = Color(0xFFC9D1E4);

  /// Seat segments on the blue pool hero: joined but not yet started, and empty.
  static const heroSeatPending = Color(0xFF5F86D6);
  static const heroSeatEmpty = Color(0xFF3D68C2);

  /// Avatar fill for the signed-in business.
  static const avatarBlue = Color(0xFF4F7FD9);

  /// Decorative circles on the Welcome hero (board O1).
  static const heroCircleA = Color(0xFFD5E1F8);
  static const heroCircleB = Color(0xFFDCE6F9);

  /// Very light blue panel used on portals.
  static const paleBlue = Color(0xFFF4F7FD);

  // Tinted backgrounds for grade and status pills
  static const goodTint = Color(0xFFE7EEFB);
  static const greenTint = Color(0xFFE3F3E8);
  static const greenTintBorder = Color(0xFFBFE3CB);
  static const amberTint = Color(0xFFFDF0E1);
  static const amberInk = Color(0xFF5C3B03);
  static const amberSoft = Color(0xFFFDF6E7);
  static const redTint = Color(0xFFFBE4E4);

  /// Track of a switch that is off.
  static const toggleOff = Color(0xFFC3CBDB);
}
