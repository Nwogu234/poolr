import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:poolr_core/poolr_core.dart';

import '../money/stripe_card_element.dart' show stripeMerchantId, stripePublishableKey;
import 'pro_payment_sheet.dart';

/// [ProPaymentSheet] backed by flutter_stripe's PaymentSheet, confirming the
/// subscription's first PaymentIntent from our `pro-checkout` edge function.
class StripeProPaymentSheet implements ProPaymentSheet {
  StripeProPaymentSheet() {
    Stripe.publishableKey = stripePublishableKey;
    if (stripeMerchantId.isNotEmpty) Stripe.merchantIdentifier = stripeMerchantId;
  }

  @override
  bool get available => true;

  late final Future<void> _ready = Stripe.instance.applySettings();

  @override
  Future<void> pay(ProCheckout checkout) async {
    await _ready;
    try {
      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          merchantDisplayName: 'Poolr',
          paymentIntentClientSecret: checkout.clientSecret,
          customerEphemeralKeySecret: checkout.ephemeralKey,
          customerId: checkout.customerId,
        ),
      );
      await Stripe.instance.presentPaymentSheet();
    } on StripeException catch (e) {
      throw ProPaymentSheetException(canceled: e.error.code == FailureCode.Canceled);
    }
  }
}
