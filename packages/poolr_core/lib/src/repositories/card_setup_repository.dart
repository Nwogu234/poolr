import '../models/card_setup.dart';

/// Starts adding a card for a business (board "Add a card").
abstract interface class CardSetupRepository {
  /// Calls the `stripe-setup-intent` edge function. [makeDefault] asks for
  /// the new card to become the business's default once Stripe confirms it.
  ///
  /// Throws with REAUTH_REQUIRED when the person must confirm it's them
  /// first (C5); callers wrap this in `withReauth`.
  Future<CardSetup> start({required String businessId, required bool makeDefault});
}
