import 'package:meta/meta.dart';

import 'money.dart';
import 'vendor.dart';

/// How a pool is paid for (`products.deal_type`).
enum DealType { monthly, oneOff, lifetime }

/// Pool length for monthly pools (`products.term`, `term_months`).
/// `rolling` has no end date.
@immutable
class PoolTerm {
  const PoolTerm.rolling() : months = null;
  const PoolTerm.fixed(int this.months);

  /// 3, 6 or 12 for a fixed term; null when rolling.
  final int? months;

  bool get isRolling => months == null;
}

/// A product a vendor lists on Poolr with its pooled prices and terms
/// (`products` + `product_tiers`, read through `deals_v`).
@immutable
class Deal {
  const Deal({
    required this.id,
    required this.vendor,
    required this.category,
    required this.dealType,
    required this.normalPrice,
    required this.tierPrices,
    this.term = const PoolTerm.rolling(),
    this.startAt = 3,
    this.priceAfter,
    this.maxSeats = 5,
    this.noticeDays = 30,
    this.included = const [],
    this.closesAt,
    this.lifetimePromise,
  });

  final String id;
  final Vendor vendor;

  /// Category name, e.g. "Payroll".
  final String category;
  final DealType dealType;

  /// The vendor's normal price on its own (per month, or once).
  final Money normalPrice;

  /// All-in price per business at each pool size, keyed by seats (e.g. 3, 4, 5).
  final Map<int, Money> tierPrices;
  final PoolTerm term;

  /// Seats needed before the pool starts and everyone is charged.
  final int startAt;

  /// Price once a fixed-term pool ends (`price_after_minor`).
  final Money? priceAfter;
  final int maxSeats;
  final int noticeDays;

  /// "What you get" list, written by the vendor.
  final List<String> included;

  /// One-off and lifetime pools close on this date if they haven't started.
  final DateTime? closesAt;

  /// What "lifetime" includes, written by the vendor and checked by Poolr.
  /// Required for lifetime deals (spec: the listing must state it exactly).
  final LifetimePromise? lifetimePromise;

  /// Price at a given pool size: the best tier the size has reached, or
  /// the start price below the start number.
  Money priceAt(int seats) {
    final sizes = tierPrices.keys.toList()..sort();
    var price = tierPrices[sizes.first]!;
    for (final s in sizes) {
      if (seats >= s) price = tierPrices[s]!;
    }
    return price;
  }

  /// The lowest price, reached when the pool is full.
  Money get bestPrice => priceAt(maxSeats);

  /// Price when the pool starts.
  Money get startPrice => priceAt(startAt);
}

/// The exact promise behind a lifetime deal (board "Lifetime deal").
@immutable
class LifetimePromise {
  const LifetimePromise({
    required this.features,
    required this.limits,
    required this.updates,
    required this.support,
    required this.ifTheyClose,
    required this.notIncluded,
  });

  final String features;
  final String limits;
  final String updates;
  final String support;
  final String ifTheyClose;
  final String notIncluded;
}
