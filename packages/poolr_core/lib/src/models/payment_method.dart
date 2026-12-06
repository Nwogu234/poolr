import 'package:meta/meta.dart';

import 'money.dart';
import 'my_pools.dart';
import 'wallet.dart';

/// A saved card with its expiry and the pools it pays for, from
/// `payment_methods` (brand, last 4, expiry, default only: the card itself
/// stays with Stripe) and the business's `pool_seats.payment_method_id`.
@immutable
class PaymentMethod {
  const PaymentMethod({
    required this.id,
    required this.brand,
    required this.last4,
    required this.expMonth,
    required this.expYear,
    this.isDefault = false,
    this.usedFor = const [],
  });

  final String id;

  /// "visa", "mastercard", "amex".
  final String brand;
  final String last4;
  final int expMonth;

  /// Four digits, e.g. 2028.
  final int expYear;
  final bool isDefault;

  /// Open seats (pledged or live) charged to this card.
  final List<CardUse> usedFor;

  /// The same card in the shape the join flow uses.
  PaymentCard get card => PaymentCard(id: id, brand: brand, last4: last4, isDefault: isDefault);
}

/// One seat a card pays for.
@immutable
class CardUse {
  const CardUse({required this.seatId, required this.productName, required this.status, this.price});

  final String seatId;
  final String productName;
  final SeatStatus status;

  /// Monthly price now; null while pledged (charged when the pool starts).
  final Money? price;
}

/// Error codes from the card RPCs, in the exception message.
class PaymentMethodException implements Exception {
  const PaymentMethodException(this.code);

  /// `remove_payment_method`: a seat still depends on the card.
  static const cardInUse = 'CARD_IN_USE';

  /// C5: confirm it's you with a fresh email code, then retry.
  static const reauthRequired = 'REAUTH_REQUIRED';

  final String code;

  @override
  String toString() => 'PaymentMethodException: $code';
}
