import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'stripe_tokenizer_stub.dart' if (dart.library.js_interop) 'stripe_tokenizer_web.dart';

/// Turns UK bank details into a Stripe `bank_account` token in the browser,
/// so the sort code never reaches Poolr's backend.
///
/// SECURITY: implementations must never log, keep or cache the details
/// they are given. They only pass them to Stripe.js and return the token id.
abstract interface class BankTokenizer {
  /// Returns a Stripe bank token id (`btok_...`). Throws
  /// [BankTokenException] when Stripe refuses the details.
  Future<String> tokenize({required String accountHolderName, required String sortCode, required String accountNumber});
}

/// Stripe refused the details or could not be reached. [message] is
/// Stripe's own plain sentence when it sent one.
class BankTokenException implements Exception {
  const BankTokenException([this.message]);

  final String? message;

  // Never include the details themselves.
  @override
  String toString() => 'BankTokenException';
}

/// Sample mode and tests: never loads Stripe and answers 'btok_sample'.
class FakeBankTokenizer implements BankTokenizer {
  const FakeBankTokenizer();

  static const token = 'btok_sample';

  @override
  Future<String> tokenize({
    required String accountHolderName,
    required String sortCode,
    required String accountNumber,
  }) async => token;
}

/// The Stripe publishable key, passed at build time:
/// `--dart-define=STRIPE_PUBLISHABLE_KEY=pk_...`. Empty when not given, in
/// which case the portal uses [FakeBankTokenizer].
class StripeConfig {
  const StripeConfig(this.publishableKey);

  const StripeConfig.fromEnvironment() : publishableKey = const String.fromEnvironment('STRIPE_PUBLISHABLE_KEY');

  final String publishableKey;

  bool get isConfigured => publishableKey.isNotEmpty;

  /// Refuses anything that is not a publishable key, so a secret or
  /// restricted key can never be shipped by mistake.
  void check() {
    if (publishableKey.startsWith('sk_') || publishableKey.startsWith('rk_')) {
      throw StateError('STRIPE_PUBLISHABLE_KEY is a secret key. Apps may only hold the publishable key (pk_).');
    }
    if (!publishableKey.startsWith('pk_')) {
      throw StateError('STRIPE_PUBLISHABLE_KEY must be a publishable key (pk_).');
    }
  }
}

/// The tokenizer the bank step uses: Stripe.js on the web when a
/// publishable key is defined, otherwise the fake.
final bankTokenizerProvider = Provider<BankTokenizer>((ref) {
  const config = StripeConfig.fromEnvironment();
  if (!config.isConfigured) return const FakeBankTokenizer();
  config.check();
  return createStripeTokenizer(config.publishableKey);
});
