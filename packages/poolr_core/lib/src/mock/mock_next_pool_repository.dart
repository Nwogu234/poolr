import '../models/money.dart';
import '../models/next_pool.dart';
import '../models/pool.dart';
import '../repositories/next_pool_repository.dart';
import 'sample_data.dart';

/// Board "Next pool": Shieldbox Pool 3 is full (5 paying £20) and Pool 4
/// has 1 business in it.
class MockNextPoolRepository implements NextPoolRepository {
  MockNextPoolRepository({this.latency = Duration.zero, Set<String>? waitingFor}) : _waiting = {...?waitingFor};

  final Duration latency;
  final Set<String> _waiting;

  static final shieldboxFull = FullPool(
    number: 3,
    seats: 5,
    price: Money.whole(20, SampleData.shieldboxDeal.normalPrice.currency),
  );

  static final shieldboxPool4 = Pool(
    id: 'p_shieldbox_4',
    deal: SampleData.shieldboxDeal,
    number: 4,
    status: PoolStatus.forming,
    startedBy: 'Harlow Physio',
    members: [PoolMember(businessName: 'Harlow Physio Ltd', joinedAt: DateTime(2026, 12, 6), startedPool: true)],
  );

  @override
  Future<NextPoolOffer?> nextPool(String dealId) async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    if (dealId != SampleData.shieldboxDeal.id) return null;
    return NextPoolOffer(
      deal: SampleData.shieldboxDeal,
      full: shieldboxFull,
      openPool: shieldboxPool4,
      waiting: _waiting.contains(dealId),
    );
  }

  @override
  Future<int> joinWaitlist(String dealId) async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    if (dealId != SampleData.shieldboxDeal.id) throw StateError('NOT_FOUND');
    _waiting.add(dealId);
    return 1;
  }
}
