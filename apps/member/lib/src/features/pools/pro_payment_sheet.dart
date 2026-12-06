import 'package:flutter/foundation.dart';
import 'package:poolr_core/poolr_core.dart';

/// The Pro payment couldn't be taken. [canceled] when the person closed
/// Stripe's sheet: not an error to show.
class ProPaymentSheetException implements Exception {
  const ProPaymentSheetException({this.canceled = false});

  final bool canceled;

  @override
  String toString() => 'ProPaymentSheetException(canceled: $canceled)';
}

/// Takes Pro's first payment with Stripe's own PaymentSheet. Card details go
/// from Stripe's sheet to Stripe and never reach Poolr's code, state, logs or
/// tests. Tests and the mock app use [PlaceholderProPaymentSheet].
abstract interface class ProPaymentSheet {
  /// Whether a real payment can be taken here. Checked before `pro-checkout`
  /// so a build without Stripe (e.g. the web release) never creates an
  /// unpaid subscription.
  bool get available;

  /// Shows the sheet for [checkout] and completes once Stripe has confirmed
  /// the payment. Throws [ProPaymentSheetException].
  Future<void> pay(ProCheckout checkout);
}

/// Stand-in for Stripe's sheet while the app runs on mock data, on the web
/// pages and in tests: "pays" at once, showing nothing.
class PlaceholderProPaymentSheet implements ProPaymentSheet {
  const PlaceholderProPaymentSheet({this.release = kReleaseMode});

  /// True in release builds, which must take payment with Stripe.
  final bool release;

  @override
  bool get available => !release;

  @override
  Future<void> pay(ProCheckout checkout) async {
    // A release build must take payment with Stripe, never pretend.
    if (release) throw StateError('Stripe is not configured (STRIPE_PUBLISHABLE_KEY)');
  }
}
