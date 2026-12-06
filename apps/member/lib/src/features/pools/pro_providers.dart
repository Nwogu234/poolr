import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../money/stripe_card_element.dart' show stripePublishableKey;
import 'pro_payment_sheet.dart';
import 'stripe_pro_payment_sheet.dart';

/// Stripe's PaymentSheet on iOS and Android when a publishable key is built
/// in; otherwise (mock data, the web pages, tests) a placeholder.
final proPaymentSheetProvider = Provider<ProPaymentSheet>((ref) {
  final native =
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android);
  return native && stripePublishableKey.isNotEmpty ? StripeProPaymentSheet() : const PlaceholderProPaymentSheet();
});

/// How often, and for how long, the Pro screen re-reads Pro after paying
/// (Stripe's webhook switches it on).
final proPollProvider = Provider<({Duration every, Duration upTo})>(
  (ref) => (every: const Duration(seconds: 2), upTo: const Duration(seconds: 20)),
);
