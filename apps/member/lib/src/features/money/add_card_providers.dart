import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_core/poolr_core.dart';

import 'card_element.dart';
import 'stripe_card_element.dart';

/// Starts a Stripe SetupIntent (`stripe-setup-intent`). Mock until the
/// Supabase implementation lands.
final cardSetupRepositoryProvider = Provider<CardSetupRepository>((ref) => MockCardSetupRepository());

/// Stripe's card element on iOS and Android when a publishable key is built
/// in; otherwise (mock data, the web pages, tests) a placeholder you can't
/// type into.
final cardElementProvider = Provider<CardElement>((ref) {
  final native =
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android);
  return native && stripePublishableKey.isNotEmpty ? StripeCardElement() : const PlaceholderCardElement();
});

/// The wallet buttons this device can show.
final cardWalletsProvider = FutureProvider.autoDispose<Set<CardWallet>>(
  (ref) => ref.watch(cardElementProvider).wallets(),
);
