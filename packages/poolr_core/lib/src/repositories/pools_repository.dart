import '../models/my_pools.dart';
import '../models/pool_outlook.dart';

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

  /// `pool_outlook`: who is leaving and what happens to the price.
  Future<PoolOutlook> outlook(String poolId);

  /// `leave_quote`, shown before giving notice.
  Future<LeaveQuote> leaveQuote(String seatId);

  /// `give_notice`: charges the last month at the normal price today.
  Future<void> giveNotice(String seatId);
}
