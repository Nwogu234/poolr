import 'dart:async';

import '../models/my_pools.dart';
import '../models/pool.dart';
import '../models/pool_outlook.dart';
import '../repositories/deals_repository.dart';
import '../repositories/pools_repository.dart';
import 'mock_deals_repository.dart';
import 'sample_data.dart';

/// In-memory pools: starts with the board 8 list and supports joining
/// and cancelling a pledge.
class MockPoolsRepository implements PoolsRepository {
  MockPoolsRepository({List<MyPool>? pools, DealsRepository? deals})
    : _pools = [...(pools ?? SampleData.myPools)],
      _deals = deals ?? MockDealsRepository();

  final List<MyPool> _pools;
  final DealsRepository _deals;
  final _changes = StreamController<List<MyPool>>.broadcast();

  /// Emails invited from the share sheet (for tests).
  final invited = <String>[];

  @override
  Stream<List<MyPool>> watchMyPools() async* {
    yield List.unmodifiable(_pools);
    yield* _changes.stream;
  }

  void _emit() => _changes.add(List.unmodifiable(_pools));

  @override
  Future<MyPoolsSummary> summary() async => SampleData.myPoolsSummary;

  @override
  Future<MyPool> myPool(String poolId) async =>
      _pools.firstWhere((p) => p.pool.id == poolId, orElse: () => throw StateError('No pool $poolId'));

  @override
  Future<List<PoolPayment>> payments(String seatId) async => const [];

  @override
  Future<JoinResult> join({required String dealId, String? poolId, required String paymentMethodId}) async {
    final existing = _pools.where((p) => p.pool.deal.id == dealId && !p.isFinished).firstOrNull;
    if (existing != null) {
      return JoinResult(poolId: existing.pool.id, seatsNow: existing.pool.joined, kickedOff: false);
    }
    final listing = await _deals.listing(dealId);
    final open = listing.openPool;
    final me = PoolMember(businessName: 'Bright Dental Ltd', joinedAt: DateTime.now(), isYou: true);
    final pool = Pool(
      id: open.id,
      deal: open.deal,
      number: open.number,
      status: open.joined + 1 >= open.deal.startAt ? PoolStatus.live : PoolStatus.forming,
      startedBy: open.startedBy,
      members: [...open.members, me],
    );
    final sizes = open.deal.tierPrices.keys.where((s) => s <= pool.joined).toList()..sort();
    _pools.insert(
      0,
      MyPool(
        seatId: 's_${open.id}',
        seatStatus: pool.status == PoolStatus.live ? SeatStatus.active : SeatStatus.pledged,
        pool: pool,
        priceNow: sizes.isEmpty ? open.deal.startPrice : open.deal.tierPrices[sizes.last]!,
        shareSlug: open.id,
      ),
    );
    _emit();
    return JoinResult(poolId: pool.id, seatsNow: pool.joined, kickedOff: pool.status == PoolStatus.live);
  }

  @override
  Future<void> cancelPledge(String seatId) async {
    _pools.removeWhere((p) => p.seatId == seatId && p.seatStatus == SeatStatus.pledged);
    _emit();
  }

  @override
  Future<void> inviteByEmail(String poolId, String email) async => invited.add(email);

  @override
  Future<PoolOutlook> outlook(String poolId) async {
    if (poolId == 'p_shieldbox_2') return SampleData.shieldboxOutlook;
    final p = await myPool(poolId);
    return PoolOutlook(priceNow: p.priceNow, waitingCount: 0);
  }

  @override
  Future<LeaveQuote> leaveQuote(String seatId) async => SampleData.shieldboxLeaveQuote;

  @override
  Future<void> giveNotice(String seatId) async {
    final i = _pools.indexWhere((p) => p.seatId == seatId);
    final p = _pools[i];
    _pools[i] = MyPool(
      seatId: p.seatId,
      seatStatus: SeatStatus.leaving,
      pool: p.pool,
      priceNow: p.priceNow,
      shareSlug: p.shareSlug,
      nextBillAt: p.nextBillAt,
    );
    _emit();
  }
}
