import '../models/my_pools.dart';

/// The signed-in business's pools: My Pools, the pool page, joining.
abstract interface class PoolsRepository {
  Stream<List<MyPool>> watchMyPools();

  Future<MyPoolsSummary> summary();

  Future<MyPool> myPool(String poolId);

  Future<List<PoolPayment>> payments(String seatId);

  /// `join_pool`: pledge a seat (free until the pool starts).
  Future<JoinResult> join({required String dealId, String? poolId, required String paymentMethodId});

  /// `cancel_pledge`, only while pledged.
  Future<void> cancelPledge(String seatId);

  /// `invite_to_pool`: emails the share link.
  Future<void> inviteByEmail(String poolId, String email);
}
