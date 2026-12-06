import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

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
/// `--dart-define=STRIPE_PUBLISHABLE_KEY=pk_...`. Empty when not given: in
/// sample mode the portal then uses [FakeBankTokenizer]; on a real backend
/// it uses [UnavailableBankTokenizer], which refuses.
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

/// A real backend with no Stripe key: refuses every try, so a sample token
/// is never sent along with a real account number.
class UnavailableBankTokenizer implements BankTokenizer {
  const UnavailableBankTokenizer();

  static const message = "Bank details can't be saved right now. Please contact Poolr.";

  @override
  Future<String> tokenize({
    required String accountHolderName,
    required String sortCode,
    required String accountNumber,
  }) async => throw const BankTokenException(message);
}

/// Whether the portal runs on Supabase (true) or on sample data (false).
/// Overridden in tests to exercise both.
final supabaseConfiguredProvider = Provider<bool>((ref) => const PoolrSupabaseConfig.fromEnvironment().isConfigured);

/// The Stripe key from the build. Overridden in tests.
final stripeConfigProvider = Provider<StripeConfig>((ref) => const StripeConfig.fromEnvironment());

/// The tokenizer the bank step uses: the fake only in sample mode (no
/// Supabase config). On a real backend, Stripe.js when a publishable key is
/// defined, otherwise [UnavailableBankTokenizer].
final bankTokenizerProvider = Provider<BankTokenizer>((ref) {
  if (!ref.watch(supabaseConfiguredProvider)) return const FakeBankTokenizer();
  final config = ref.watch(stripeConfigProvider);
  if (!config.isConfigured) return const UnavailableBankTokenizer();
  config.check();
  return createStripeTokenizer(config.publishableKey);
});
