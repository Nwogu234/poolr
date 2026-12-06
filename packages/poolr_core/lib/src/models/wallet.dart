import 'package:meta/meta.dart';

/// A saved card, from `payment_methods` (card details stay with Stripe).
@immutable
class PaymentCard {
  const PaymentCard({required this.id, required this.brand, required this.last4, this.isDefault = false});

  final String id;

  /// "visa", "mastercard", "amex".
  final String brand;
  final String last4;
  final bool isDefault;
}
