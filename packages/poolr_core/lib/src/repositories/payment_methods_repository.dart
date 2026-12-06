import '../models/payment_method.dart';

/// The business's saved cards (board "Payment methods"). Cards are added
/// with Stripe's own sheet (`stripe-setup-intent`), never through our code.
abstract interface class PaymentMethodsRepository {
  /// Reads `payment_methods` and which seats use each card; emits again
  /// after every change. Default card first.
  Stream<List<PaymentMethod>> watchPaymentMethods();

  /// `remove_payment_method`. Throws CARD_IN_USE while a seat depends on
  /// the card, and REAUTH_REQUIRED (C5) without a recent email code.
  Future<void> remove(String paymentMethodId);

  /// Makes this card the default for new pools. Not in the API contract yet.
  Future<void> setDefault(String paymentMethodId);
}
