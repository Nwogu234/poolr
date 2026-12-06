import '../models/next_pool.dart';

/// "Pool is full, join the next one" (board "Next pool", 4c).
abstract interface class NextPoolRepository {
  /// The full pool and the next pool for a deal (reads the deal, its pools
  /// and the business's own `seat_waitlist` row). Null when no pool of the
  /// deal is full.
  Future<NextPoolOffer?> nextPool(String dealId);

  /// `join_waitlist(p_product_id, p_business_id)`: tell the business if a
  /// seat frees up in a full pool (offered Pro first). Returns `position`.
  /// Throws with the error code (`NOT_ALLOWED`, `NOT_FOUND`) as the message.
  Future<int> joinWaitlist(String dealId);
}
