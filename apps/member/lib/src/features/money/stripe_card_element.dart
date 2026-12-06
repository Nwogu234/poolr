import 'package:flutter/foundation.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../l10n.dart';
import 'card_element.dart';

/// Stripe's publishable key, set at build time
/// (`--dart-define=STRIPE_PUBLISHABLE_KEY=pk_...`). Publishable keys are
/// meant to ship in apps; secret keys never do.
const stripePublishableKey = String.fromEnvironment('STRIPE_PUBLISHABLE_KEY');

/// Apple Pay merchant id (`--dart-define=STRIPE_MERCHANT_ID=merchant...`).
const stripeMerchantId = String.fromEnvironment('STRIPE_MERCHANT_ID');

/// Google Pay against Stripe's test environment unless built for live.
const _googlePayTest = !bool.fromEnvironment('STRIPE_LIVE');

/// [CardElement] backed by flutter_stripe: Stripe's native card form
/// ([CardFormField]) and Apple Pay / Google Pay, confirming a SetupIntent
/// created by our `stripe-setup-intent` edge function.
///
/// The card form never gives us the card: we only read whether it is
/// complete (`dangerouslyGetFullCardDetails` stays off).
class StripeCardElement implements CardElement {
  StripeCardElement() {
    Stripe.publishableKey = stripePublishableKey;
    if (stripeMerchantId.isNotEmpty) Stripe.merchantIdentifier = stripeMerchantId;
  }

  late final Future<void> _ready = Stripe.instance.applySettings();

  @override
  Widget field({required ValueChanged<bool> onComplete}) => _StripeCardForm(onComplete: onComplete);

  @override
  Future<Set<CardWallet>> wallets() async {
    await _ready;
    final supported = await Stripe.instance.isPlatformPaySupported(
      googlePay: const IsGooglePaySupportedParams(testEnv: _googlePayTest),
    );
    if (!supported) return const {};
    return switch (defaultTargetPlatform) {
      TargetPlatform.iOS when stripeMerchantId.isNotEmpty => const {CardWallet.applePay},
      TargetPlatform.android => const {CardWallet.googlePay},
      _ => const {},
    };
  }

  @override
  Widget walletButton(CardWallet wallet, {required VoidCallback? onPressed}) => IgnorePointer(
    ignoring: onPressed == null,
    child: SizedBox(
      height: 48,
      child: PlatformPayButton(
        // Apple and Google require their own buttons.
        type: PlatformButtonType.plain,
        appearance: wallet == CardWallet.applePay ? PlatformButtonStyle.black : PlatformButtonStyle.white,
        borderRadius: PoolrRadius.md.toInt(),
        onPressed: onPressed ?? () {},
      ),
    ),
  );

  @override
  Future<void> confirmCard({required String clientSecret, required CardBilling billing}) async {
    await _ready;
    final postcode = _clean(billing.postcode);
    await _guard(
      () => Stripe.instance.confirmSetupIntent(
        paymentIntentClientSecret: clientSecret,
        params: PaymentMethodParams.card(
          paymentMethodData: PaymentMethodData(
            billingDetails: BillingDetails(
              name: _clean(billing.name),
              address: postcode == null
                  ? null
                  : Address(city: null, country: 'GB', line1: null, line2: null, postalCode: postcode, state: null),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Future<void> confirmWallet(CardWallet wallet, {required String clientSecret}) async {
    await _ready;
    final params = switch (wallet) {
      CardWallet.applePay => const PlatformPayConfirmParams.applePay(
        applePay: ApplePayParams(
          merchantCountryCode: 'GB',
          currencyCode: 'GBP',
          // A £0 check: nothing is charged.
          cartItems: [ApplePayCartSummaryItem.immediate(label: 'Poolr', amount: '0.00')],
        ),
      ),
      CardWallet.googlePay => const PlatformPayConfirmParams.googlePay(
        googlePay: GooglePayParams(
          testEnv: _googlePayTest,
          merchantCountryCode: 'GB',
          currencyCode: 'GBP',
          merchantName: 'Poolr',
        ),
      ),
    };
    await _guard(
      () => Stripe.instance.confirmPlatformPaySetupIntent(clientSecret: clientSecret, confirmParams: params),
    );
  }

  static String? _clean(String? s) {
    final t = s?.trim();
    return (t == null || t.isEmpty) ? null : t;
  }

  /// Maps Stripe's errors to [CardElementException], keeping only Stripe's
  /// display message (no card data is ever in it).
  static Future<void> _guard(Future<Object?> Function() call) async {
    try {
      await call();
    } on StripeException catch (e) {
      throw CardElementException(canceled: e.error.code == FailureCode.Canceled, message: e.error.localizedMessage);
    }
  }
}

class _StripeCardForm extends StatelessWidget {
  const _StripeCardForm({required this.onComplete});

  final ValueChanged<bool> onComplete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: CardFormField(
        // Billing postcode is our own field below, as on the board.
        enablePostalCode: false,
        countryCode: 'GB',
        numberHintText: l10n.addCardNumberHint,
        expirationHintText: l10n.addCardExpiryHint,
        cvcHintText: l10n.addCardCvcHint,
        style: CardFormStyle(
          backgroundColor: PoolrColors.white,
          borderColor: PoolrColors.field,
          borderWidth: 1,
          borderRadius: PoolrRadius.md.toInt(),
          cursorColor: PoolrColors.blue,
          textColor: PoolrColors.navy,
          textErrorColor: PoolrColors.red,
          placeholderColor: PoolrColors.slate,
          fontSize: 15,
        ),
        // Only "complete" is read; the details object holds no full number.
        onCardChanged: (details) => onComplete(details?.complete ?? false),
      ),
    );
  }
}
