import 'package:meta/meta.dart';

import 'deal.dart';
import 'money.dart';
import 'pool.dart';

/// The pool a member wanted, now full: "Pool 3 is full. 5 businesses are
/// paying £20." (board "Next pool", 4c).
@immutable
class FullPool {
  const FullPool({required this.number, required this.seats, required this.price});

  /// `pools.number`.
  final int number;

  /// Seats taken (pledged or active).
  final int seats;

  /// `pools.current_price_minor`: what each business in it pays now.
  final Money price;
}

/// A deal whose pool is full, with the pool the next joiner goes into and
/// whether the business already asked to hear about a freed seat.
@immutable
class NextPoolOffer {
  const NextPoolOffer({required this.deal, required this.full, required this.openPool, this.waiting = false});

  final Deal deal;
  final FullPool full;

  /// The forming pool a joiner goes into ("Pool 4"), same prices and terms.
  final Pool openPool;

  /// The business has a `seat_waitlist` row for this deal.
  final bool waiting;
}
