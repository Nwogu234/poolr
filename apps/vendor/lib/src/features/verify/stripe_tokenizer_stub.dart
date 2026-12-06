import 'bank_tokenizer.dart';

/// Outside the browser there is no Stripe.js (the portal is Flutter Web).
BankTokenizer createStripeTokenizer(String publishableKey) =>
    throw UnsupportedError('Stripe.js bank tokens need the web build.');
