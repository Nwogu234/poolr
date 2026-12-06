import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_supabase/poolr_supabase.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../data/backend.dart';
import 'deal_data.dart';

final dealRepositoryProvider = Provider<DealRepository>((ref) => DealRepository(ref.watch(poolrApiProvider)));

/// Board V3 against the backend: `vendor_pools` for the product and its
/// prices, `vendor_dashboard` for the fee and renewals, and the `products`
/// row for the fields the page shows but `vendor_pools` doesn't carry.
/// Saves with `save_product`.
class DealRepository {
  DealRepository(this._api);

  final PoolrApi _api;

  /// The `products` columns the page reads and sends back on save. Every
  /// field `save_product` writes is here, so saving never blanks one.
  static const productColumns = [
    'id',
    'category_id',
    'summary',
    'description',
    'kind',
    'deal_type',
    'term',
    'term_months',
    'includes',
    'lifetime_terms',
    'service_radius_km',
    'service_postcode',
    'notice_days',
    'ends_after_months',
    'price_after_minor',
  ];

  Future<DealRecord?> load(String vendorId) async {
    final answers = await Future.wait([
      _api.rpc<Object?>('vendor_pools', params: {'p_vendor_id': vendorId}),
      _api.rpc<Object?>('vendor_dashboard', params: {'p_vendor_id': vendorId}),
    ]);
    final pools = _map(answers[0]);
    final dashboard = _map(answers[1]);
    final products = [for (final p in (pools['products'] as List?) ?? const []) _map(p)];
    final product = products.where((p) => p['status'] != 'retired').firstOrNull;
    if (product == null) return null;
    final productId = product['product_id'] as String;

    final rows = await _api.select('products', columns: productColumns, eq: {'id': productId});
    final regions = await _api.select(
      'product_regions',
      columns: const ['country_code'],
      eq: {'product_id': productId},
    );
    return mapDeal(
      product: product,
      dashboard: dashboard,
      row: rows.isEmpty ? const {} : rows.first,
      regions: [for (final r in regions) r['country_code']! as String],
    );
  }

  /// Maps the answers into the page's models. [product] is one of
  /// `vendor_pools().products`, [row] the `products` row.
  static DealRecord mapDeal({
    required Map<String, Object?> product,
    required Map<String, Object?> dashboard,
    required Map<String, Object?> row,
    required List<String> regions,
  }) {
    final normal = (product['normal_price_minor']! as num).toInt();
    final renewalPct = (_map(dashboard['renewals'])['pct'] as num?)?.toDouble();
    final stored = Map<String, Object?>.of(row)..remove('id');
    return DealRecord(
      productId: product['product_id']! as String,
      product: stored,
      regions: regions,
      deal: VendorDeal(
        name: product['name']! as String,
        summary: (row['summary'] as String?) ?? '',
        grade: stampGrade(dashboard['grade'] as String?),
        currency: (product['currency'] as String?) ?? 'GBP',
        normalPriceMinor: normal,
        tierPricesMinor: {
          for (final t in (product['tiers'] as List?) ?? const [])
            (_map(t)['seats']! as num).toInt(): (_map(t)['price_minor']! as num).toInt(),
        },
        startAt: (product['start_at'] as num?)?.toInt() ?? 3,
        // TODO(contract): a rolling deal has no length; the tile still
        // needs one, so it shows 12 months (the board's) until it's designed.
        termMonths: ((row['term_months'] ?? row['ends_after_months']) as num?)?.toInt() ?? 12,
        priceAfterMinor: (row['price_after_minor'] as num?)?.toInt() ?? normal,
        // TODO(contract): null means the rules' default notice, which no read
        // returns; 30 days is today's default.
        noticeDays: (row['notice_days'] as num?)?.toInt() ?? 30,
        includes: [
          for (final i in (row['includes'] as List?) ?? const [])
            if (i is String) i,
        ],
        feeBps: (dashboard['fee_bps']! as num).toInt(),
        // TODO(contract): no read gives the Outstanding fee as a number
        // (only the text perk in vendor_dashboard().next_grade.perks).
        outstandingFeeBps: 700,
        renewalsInTen: renewalPct == null ? null : (renewalPct / 10).round(),
      ),
    );
  }

  /// Saves the deal as a draft with `save_product`. Fields the page
  /// doesn't edit are sent back as read. Tiers below [startAt] are left out
  /// (the backend refuses them).
  Future<void> save({
    required String vendorId,
    required DealRecord record,
    required int normalPriceMinor,
    required Map<int, int> tierPricesMinor,
    required int startAt,
    required List<String> includes,
  }) async {
    final tiers = {...record.deal.tierPricesMinor, ...tierPricesMinor}.entries.where((e) => e.key >= startAt).toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    await _api.rpc<Object?>(
      'save_product',
      params: {
        'p_vendor_id': vendorId,
        'p_product': {
          ...record.product,
          'id': record.productId,
          'name': record.deal.name,
          'normal_price_minor': normalPriceMinor,
          'start_at': startAt,
          'includes': includes,
        },
        'p_tiers': [
          for (final t in tiers) {'seats': t.key, 'price_minor': t.value},
        ],
        'p_regions': record.regions,
      },
    );
  }
}

/// `vendors.grade` to the badge; a vendor without a grade yet is Vetted.
StampGrade stampGrade(String? grade) => switch (grade) {
  'outstanding' => StampGrade.outstanding,
  'good' => StampGrade.good,
  'requires_improvement' => StampGrade.requiresImprovement,
  'inadequate' => StampGrade.inadequate,
  _ => StampGrade.vetted,
};

/// A short plain sentence for a refused save: the backend's hint when it
/// gave one.
String saveErrorText(Object error) {
  if (error is PoolrRpcException) {
    final hint = error.hint;
    if (hint != null && hint.trim().isNotEmpty) return hint;
    switch (error.code) {
      case 'NOT_ALLOWED':
        return 'Only the owner can change the deal.';
      case 'VENDOR_NOT_APPROVED':
        return "You can change the deal once you're approved.";
      case 'TIERS_INVALID':
        return 'Check the prices: each must be below your normal price and go down as a pool grows.';
    }
  }
  return "We couldn't save your changes. Try again.";
}

Map<String, Object?> _map(Object? json) => json is Map ? json.cast<String, Object?>() : const {};
