import 'package:meta/meta.dart';

import 'money.dart';
import 'pool.dart';

/// `seats.status` for the signed-in business.
enum SeatStatus { pledged, active, leaving, ended }

/// One of the business's pools on My Pools (board 8), from `my_pools`.
@immutable
class MyPool {
  const MyPool({
    required this.seatId,
    required this.seatStatus,
    required this.pool,
    required this.priceNow,
    required this.shareSlug,
    this.nextBillAt,
    this.endedAt,
  });

  final String seatId;
  final SeatStatus seatStatus;
  final Pool pool;
  final Money priceNow;
  final String shareSlug;
  final DateTime? nextBillAt;
  final DateTime? endedAt;

  bool get isFinished => seatStatus == SeatStatus.ended || pool.status == PoolStatus.ended;

  /// Waiting to start: the member's action is to share it.
  bool get needsSharing => !isFinished && pool.status == PoolStatus.forming;
}

/// The navy summary on My Pools, from `my_pools_summary`.
@immutable
class MyPoolsSummary {
  const MyPoolsSummary({required this.monthlyTotal, required this.savedThisYear, this.nextPayment});

  final Money monthlyTotal;
  final Money savedThisYear;
  final NextPayment? nextPayment;
}

@immutable
class NextPayment {
  const NextPayment({required this.amount, required this.vendorName, required this.dueAt});

  final Money amount;
  final String vendorName;
  final DateTime dueAt;
}

/// A charge on the pool page's Payments card, from `pool_payments`.
@immutable
class PoolPayment {
  const PoolPayment({required this.chargeId, required this.amount, required this.paidAt, this.invoiceNumber});

  final String chargeId;
  final Money amount;
  final DateTime paidAt;
  final String? invoiceNumber;
}

/// What `join_pool` returns.
@immutable
class JoinResult {
  const JoinResult({required this.poolId, required this.seatsNow, required this.kickedOff});

  final String poolId;
  final int seatsNow;

  /// This join started the pool, so everyone is charged now.
  final bool kickedOff;
}
