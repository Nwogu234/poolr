import 'package:meta/meta.dart';

/// What the `stripe-setup-intent` edge function returns to start saving a
/// card. The app hands [clientSecret] to Stripe's own card element (or Apple
/// Pay / Google Pay), which sends the card straight to Stripe. Poolr never
/// sees the card number; the saved card shows up in `payment_methods`
/// (brand and last 4 only) once Stripe's webhook confirms it.
@immutable
class CardSetup {
  const CardSetup({required this.clientSecret, required this.customerId, required this.ephemeralKey});

  /// The SetupIntent's client secret. Short-lived; never log or store it.
  final String clientSecret;
  final String customerId;
  final String ephemeralKey;

  @override
  String toString() => 'CardSetup(customer: $customerId)';
}
