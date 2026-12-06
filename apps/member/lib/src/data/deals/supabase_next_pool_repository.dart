import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import 'next_pool_mapper.dart';

/// [NextPoolRepository]: the deal and its forming pool from [DealsRepository],
/// the business's own `seat_waitlist` row, and `join_waitlist`.
class SupabaseNextPoolRepository implements NextPoolRepository {
  SupabaseNextPoolRepository(this._api, {required this.deals, required this.businessId});

  final PoolrApi _api;
  final DealsRepository deals;

  /// The signed-in member's business, or null when signed out / no business.
  final String? Function() businessId;

  @override
  Future<NextPoolOffer?> nextPool(String dealId) async {
    final listing = await deals.listing(dealId);
    final biz = businessId();
    var waiting = false;
    if (biz != null) {
      final rows = await _api.select(
        'seat_waitlist',
        columns: const ['product_id', 'business_id'],
        eq: {'product_id': dealId, 'business_id': biz},
        limit: 1,
      );
      waiting = rows.isNotEmpty;
    }
    return nextPoolOfferOf(listing, waiting: waiting);
  }

  @override
  Future<int> joinWaitlist(String dealId) async {
    final biz = businessId();
    if (biz == null) throw StateError('NOT_SIGNED_IN');
    try {
      final json = await _api.rpc<Object?>('join_waitlist', params: {'p_product_id': dealId, 'p_business_id': biz});
      final position = json is Map ? json['position'] : null;
      return position is num ? position.toInt() : 1;
    } on PoolrRpcException catch (e) {
      // Interface: the error code is the message (NOT_ALLOWED, NOT_FOUND, ...).
      throw StateError(e.code);
    }
  }
}
