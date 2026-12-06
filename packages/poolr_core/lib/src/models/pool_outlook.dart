import 'package:meta/meta.dart';

import 'money.dart';

/// Another business giving notice in the member's pool (board 9d).
@immutable
class Leaver {
  const Leaver({required this.businessName, required this.leavesAt});

  final String businessName;
  final DateTime leavesAt;
}

/// What happens to the pool's price while a seat is empty (board 9d),
/// from `pool_outlook`. Follows the leaving rules: the leaver's last
/// month funds one protected month, then Poolr's price guarantee, then
/// the price follows the real pool size until someone joins.
@immutable
class PoolOutlook {
  const PoolOutlook({
    required this.priceNow,
    required this.waitingCount,
    this.leaver,
    this.protectedUntil,
    this.guaranteeUntil,
    this.priceAfter,
  });

  final Money priceNow;
  final Leaver? leaver;

  /// End of the month the leaver's normal-price month pays for.
  final DateTime? protectedUntil;

  /// End of Poolr's price guarantee; null when there is none.
  final DateTime? guaranteeUntil;

  /// The price for the smaller pool if the seat is still empty.
  final Money? priceAfter;

  /// Businesses waiting for this vendor that Poolr offers the seat to.
  final int waitingCount;

  /// Months the price stays the same: the protected month plus the guarantee.
  int get monthsHeld =>
      1 + (guaranteeUntil == null || protectedUntil == null ? 0 : _months(protectedUntil!, guaranteeUntil!));

  /// Months covered by Poolr's guarantee.
  int get guaranteeMonths =>
      guaranteeUntil == null || protectedUntil == null ? 0 : _months(protectedUntil!, guaranteeUntil!);

  static int _months(DateTime a, DateTime b) => (b.year - a.year) * 12 + b.month - a.month;
}

/// `leave_quote`: what leaving costs, shown before the button (board 9e).
@immutable
class LeaveQuote {
  const LeaveQuote({
    required this.noticeDays,
    required this.leavesAt,
    required this.lastMonth,
    required this.normalPrice,
    this.committedUntil,
  });

  final int noticeDays;
  final DateTime leavesAt;

  /// Charged today: the leaver's last month at the vendor's normal price.
  final Money lastMonth;
  final Money normalPrice;

  /// Fixed-term pools: in for the term unless someone takes the seat.
  final DateTime? committedUntil;

  bool get isCommitted => committedUntil != null;
}
