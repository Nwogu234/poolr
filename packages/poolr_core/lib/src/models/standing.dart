import 'package:meta/meta.dart';

import 'pool.dart';

/// The signed-in member's standing and what it's based on (board "Your
/// standing"). The level is `profiles.standing`; the counts are not in the
/// contract yet: the shape is a proposal for Backend.
@immutable
class MemberStanding {
  const MemberStanding({
    required this.businessName,
    required this.level,
    required this.onTimeMonths,
    required this.paymentsOnTime,
    required this.paymentsDue,
    required this.poolsCompletedOrIn,
    required this.leftWithReplacement,
    required this.poolsLeft,
    required this.problemsRaised,
    required this.problemsUpheld,
    required this.lostChargebacks,
    this.trustedMonths = 6,
    this.longStandingMonths = 12,
    this.detailsKnown = true,
  });

  final String businessName;

  /// `profiles.standing`.
  final Standing level;

  /// Months in a row of on-time payments, counted by the daily `standing` job.
  final int onTimeMonths;

  final int paymentsOnTime;
  final int paymentsDue;
  final int poolsCompletedOrIn;
  final int leftWithReplacement;
  final int poolsLeft;
  final int problemsRaised;
  final int problemsUpheld;
  final int lostChargebacks;

  /// Rules (Admin: Member standing): months to Trusted and Long-standing.
  final int trustedMonths;
  final int longStandingMonths;

  /// False when only the level is known (the counts above are zeros, not
  /// facts): the screen then hides the progress and the "based on" rows.
  final bool detailsKnown;

  /// The level after this one, or null at Long-standing.
  Standing? get nextLevel => switch (level) {
    Standing.member => Standing.trusted,
    Standing.trusted => Standing.longStanding,
    Standing.longStanding => null,
  };

  /// Months of on-time payments still needed for [nextLevel].
  int get monthsToNext => switch (nextLevel) {
    Standing.trusted => (trustedMonths - onTimeMonths).clamp(0, trustedMonths),
    Standing.longStanding => (longStandingMonths - onTimeMonths).clamp(0, longStandingMonths),
    _ => 0,
  };

  /// How far along to [nextLevel], 0 to 1.
  double get progress => switch (nextLevel) {
    Standing.trusted => (onTimeMonths / trustedMonths).clamp(0, 1).toDouble(),
    Standing.longStanding => (onTimeMonths / longStandingMonths).clamp(0, 1).toDouble(),
    _ => 1,
  };
}
