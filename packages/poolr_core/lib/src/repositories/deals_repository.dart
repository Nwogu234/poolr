import '../models/deal.dart';
import '../models/pool.dart';

/// A deal with the pool a new member would join right now.
class DealListing {
  const DealListing({required this.deal, required this.openPool, this.fullPoolNumber});

  final Deal deal;

  /// The forming pool a joiner goes into.
  final Pool openPool;

  /// Set when the pool the member was shown just filled ("Pool 3 is full").
  final int? fullPoolNumber;
}

/// Read access to deals. The Supabase implementation reads the public
/// deal views under row-level security; the mock serves board data.
abstract interface class DealsRepository {
  /// "Pools filling now" on the home screen, optionally for one category.
  Future<List<DealListing>> fillingNow({String? category});

  /// Category chips shown on the home screen, in order.
  Future<List<String>> categories();

  Future<DealListing> listing(String dealId);

  /// Pools matching what the business pays for (onboarding, board O7).
  Future<List<DealListing>> forInterests(Set<String> categoryNames);
}
