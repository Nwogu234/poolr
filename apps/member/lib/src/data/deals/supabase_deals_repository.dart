import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import 'deals_mapper.dart';

/// [DealsRepository] over the public deal reads: `deals_v` joined in the app
/// with `products`, `product_tiers`, forming `pools` and `categories`. All
/// of these are readable signed out (live deals of approved vendors only).
///
/// Joining is not here: `join_pool` / `join_by_link` belong to
/// [PoolsRepository.join].
class SupabaseDealsRepository implements DealsRepository {
  SupabaseDealsRepository(this._api, {this.vendors, this.projectUrl});

  final PoolrApi _api;

  /// Fills the full vendor profile on the deal page; the card-level vendor
  /// from `deals_v` is used when null.
  final VendorRepository? vendors;

  /// Supabase project URL, for public logo URLs (`logos` bucket).
  final String? projectUrl;

  /// "All" is the first chip; the screen treats index 0 as no filter.
  static const allLabel = 'All';

  @override
  Future<List<String>> categories() async {
    final rows = await _categories();
    return [allLabel, for (final r in rows) ?str(r['name'])];
  }

  @override
  Future<List<DealListing>> fillingNow({String? category}) async {
    final cats = await _categories();
    String? categoryId;
    if (category != null && category != allLabel) {
      categoryId = str(cats.firstWhere((c) => c['name'] == category, orElse: () => const {})['id']);
      if (categoryId == null) return const [];
    }
    return _listings(eq: {'category_id': ?categoryId}, cats: cats);
  }

  @override
  Future<List<DealListing>> forInterests(Set<String> categoryNames) async {
    if (categoryNames.isEmpty) return const [];
    final cats = await _categories();
    final all = await _listings(cats: cats);
    // One match per interest, the fullest pool first (board O7), at most 3.
    all.sort((a, b) => b.openPool.joined.compareTo(a.openPool.joined));
    final picked = <DealListing>[];
    for (final name in categoryNames) {
      final match = all.where((l) => l.deal.category == name && !picked.contains(l)).firstOrNull;
      if (match != null) picked.add(match);
      if (picked.length == 3) break;
    }
    return picked;
  }

  @override
  Future<DealListing> listing(String dealId) async {
    final found = await _listings(eq: {'product_id': dealId}, productId: dealId);
    if (found.isEmpty) throw StateError('NOT_FOUND');
    final l = found.single;
    final v = vendors;
    if (v == null) return l;
    final full = await v.vendor(l.deal.vendor.id);
    final d = l.deal;
    final deal = Deal(
      id: d.id,
      vendor: full,
      category: d.category,
      dealType: d.dealType,
      normalPrice: d.normalPrice,
      tierPrices: d.tierPrices,
      term: d.term,
      startAt: d.startAt,
      priceAfter: d.priceAfter,
      maxSeats: d.maxSeats,
      noticeDays: d.noticeDays,
      included: d.included,
      closesAt: d.closesAt,
      lifetimePromise: d.lifetimePromise,
    );
    final p = l.openPool;
    return DealListing(
      deal: deal,
      openPool: Pool(
        id: p.id,
        deal: deal,
        number: p.number,
        status: p.status,
        members: p.members,
        startedBy: p.startedBy,
      ),
    );
  }

  Future<List<Map<String, Object?>>> _categories() =>
      _api.select('categories', columns: categoryColumns, orderBy: 'name');

  /// Reads the deals matching [eq] and everything a card or deal page needs.
  /// With [productId] the side tables are filtered to that product; without,
  /// they're read whole (only live deals are visible, a small set).
  Future<List<DealListing>> _listings({
    Map<String, Object?> eq = const {},
    String? productId,
    List<Map<String, Object?>>? cats,
  }) async {
    final rows = await _api.select('deals_v', columns: dealsViewColumns, eq: eq);
    if (rows.isEmpty) return const [];
    final byProduct = productId == null ? const <String, Object?>{} : {'product_id': productId};
    final results = await Future.wait([
      _api.select('products', columns: productColumns, eq: {'id': ?productId}),
      _api.select('product_tiers', columns: tierColumns, eq: byProduct),
      _api.select('pools', columns: poolColumns, eq: {...byProduct, 'status': 'forming'}),
      if (cats == null) _categories(),
    ]);
    final products = {for (final p in results[0]) str(p['id']): p};
    final tiers = <String?, List<Map<String, Object?>>>{};
    for (final t in results[1]) {
      (tiers[str(t['product_id'])] ??= []).add(t);
    }
    final pools = {for (final p in results[2]) str(p['id']): p};
    final categoryNames = {for (final c in cats ?? results[3]) str(c['id']): str(c['name']) ?? ''};

    return [
      for (final row in rows)
        () {
          final id = str(row['product_id']);
          final deal = dealOf(
            view: row,
            product: products[id] ?? const {},
            tiers: tiers[id] ?? const [],
            vendor: cardVendorOf(row, projectUrl: projectUrl),
            category: categoryNames[str(row['category_id'])] ?? '',
          );
          // CONTRACT GAP: with no forming pool the next pool's number isn't
          // readable (full pools are visible to their members only).
          final forming = pools[str(row['forming_pool_id'])];
          return DealListing(
            deal: deal,
            openPool: openPoolOf(deal: deal, view: row, pool: forming),
          );
        }(),
    ];
  }
}
