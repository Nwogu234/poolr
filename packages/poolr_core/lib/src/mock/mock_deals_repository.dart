import '../models/deal.dart';
import '../models/pool.dart';
import '../repositories/deals_repository.dart';
import 'sample_data.dart';

/// Serves the board sample data, for development and tests, until the
/// backend endpoints exist.
class MockDealsRepository implements DealsRepository {
  MockDealsRepository({this.latency = Duration.zero});

  final Duration latency;

  late final List<DealListing> _all = [
    DealListing(deal: SampleData.payflowDeal, openPool: SampleData.payflowPool),
    DealListing(deal: SampleData.shieldboxDeal, openPool: SampleData.shieldboxPool, fullPoolNumber: 3),
    DealListing(deal: SampleData.tidybooksDeal, openPool: SampleData.tidybooksPool),
  ];

  /// Deals that only appear in the onboarding matches (board O7).
  late final List<DealListing> _matchesOnly = [
    DealListing(deal: SampleData.ledgerlyDeal, openPool: _pool(SampleData.ledgerlyDeal, 0)),
    DealListing(deal: SampleData.booksyDeal, openPool: _pool(SampleData.booksyDeal, 1)),
  ];

  /// A newly vetted vendor's first pool (vendor profile 4b).
  late final DealListing _clearcall = DealListing(
    deal: SampleData.clearcallDeal,
    openPool: _pool(SampleData.clearcallDeal, 0),
  );

  static Pool _pool(Deal deal, int members) => Pool(
    id: 'p_${deal.id}',
    deal: deal,
    number: 1,
    status: PoolStatus.forming,
    startedBy: 'Poolr member',
    members: [
      for (var i = 0; i < members; i++) PoolMember(businessName: 'Business ${i + 1}', joinedAt: DateTime(2026, 12)),
    ],
  );

  @override
  Future<List<String>> categories() async {
    await Future<void>.delayed(latency);
    return SampleData.categories;
  }

  @override
  Future<List<DealListing>> fillingNow({String? category}) async {
    await Future<void>.delayed(latency);
    if (category == null || category == 'All') return _all;
    return _all.where((l) => l.deal.category == category).toList();
  }

  @override
  Future<List<DealListing>> forInterests(Set<String> categoryNames) async {
    await Future<void>.delayed(latency);
    // One match per interest, in the order the interests are listed (board O7).
    final candidates = [..._matchesOnly, ..._all];
    final picked = <DealListing>[];
    for (final category in SampleData.interestCategories.map((c) => c.name).where(categoryNames.contains)) {
      final match = candidates.where((l) => l.deal.category == category && !picked.contains(l)).firstOrNull;
      if (match != null) picked.add(match);
    }
    return picked.take(3).toList();
  }

  @override
  Future<DealListing> listing(String dealId) async {
    await Future<void>.delayed(latency);
    return [
      ..._all,
      ..._matchesOnly,
      _clearcall,
    ].firstWhere((l) => l.deal.id == dealId, orElse: () => throw StateError('No deal $dealId'));
  }
}
