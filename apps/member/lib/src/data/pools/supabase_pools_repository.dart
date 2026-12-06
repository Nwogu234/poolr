import 'dart:async';

import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import 'pool_events.dart';
import 'pools_mapper.dart';

/// [PoolsRepository] on the backend: `my_pools` + `pool_members` (+ the
/// product's tiers and terms read from `products` / `product_tiers`), kept
/// fresh by the `pool_events` realtime channel of each open pool.
class SupabasePoolsRepository implements PoolsRepository {
  SupabasePoolsRepository(this._api, {required this._businessId});

  final PoolrApi _api;
  final String Function() _businessId;

  /// Refreshers of the live [watchMyPools] streams, run after each change.
  final _refreshers = <Future<void> Function()>{};

  @override
  Stream<List<MyPool>> watchMyPools() {
    late final StreamController<List<MyPool>> out;
    final events = <String, StreamSubscription<String>>{};
    var generation = 0;
    var cancelled = false;

    void syncEvents(List<MyPool> pools, Future<void> Function() refresh) {
      final open = {
        for (final p in pools)
          if (!p.isFinished) p.pool.id,
      };
      for (final id in events.keys.where((id) => !open.contains(id)).toList()) {
        unawaited(events.remove(id)!.cancel());
      }
      for (final id in open.where((id) => !events.containsKey(id))) {
        // Comments do not change My Pools; seats, status and prices do.
        events[id] = poolEventKinds(
          _api,
          id,
        ).where((kind) => kind != 'comment').listen((_) => unawaited(refresh()), onError: (Object _) {});
      }
    }

    Future<void> refresh() async {
      final mine = ++generation;
      try {
        final pools = await _fetchMyPools();
        if (cancelled || mine != generation) return;
        out.add(pools);
        syncEvents(pools, refresh);
      } on Object catch (e, s) {
        if (!cancelled && mine == generation) out.addError(e, s);
      }
    }

    out = StreamController<List<MyPool>>(
      onListen: () {
        _refreshers.add(refresh);
        unawaited(refresh());
      },
      onCancel: () {
        cancelled = true;
        _refreshers.remove(refresh);
        for (final s in events.values) {
          unawaited(s.cancel());
        }
        events.clear();
      },
    );
    return out.stream;
  }

  Future<void> _refreshAll() => Future.wait(_refreshers.toList().map((r) => r()));

  Future<List<MyPool>> _fetchMyPools() async {
    final rows = _rows(await _api.rpc<Object?>('my_pools', params: {'p_business_id': _businessId()}));
    final productIds = {for (final r in rows) r['product_id']}.whereType<String>().toList();
    final (members, facts) = await (
      Future.wait([for (final r in rows) _members(r['pool_id'])]),
      Future.wait([for (final id in productIds) _productFacts(id)]),
    ).wait;
    final factsById = {for (final (i, id) in productIds.indexed) id: facts[i]};
    return [
      for (final (i, r) in rows.indexed)
        myPoolFrom(r, members: members[i], facts: factsById[r['product_id']] ?? const ProductFacts()),
    ];
  }

  Future<List<Object?>> _members(Object? poolId) async {
    final res = await _api.rpc<Object?>('pool_members', params: {'p_pool_id': poolId});
    return res is List ? res : const [];
  }

  Future<ProductFacts> _productFacts(String productId) async {
    final (products, tiers) = await (
      _api.select('products', columns: productColumns, eq: {'id': productId}, limit: 1),
      _api.select('product_tiers', columns: productTierColumns, eq: {'product_id': productId}, orderBy: 'seats'),
    ).wait;
    return ProductFacts(product: products.firstOrNull, tiers: tiers);
  }

  static List<Json> _rows(Object? res) => [
    if (res is List)
      for (final r in res.whereType<Map<Object?, Object?>>()) r.cast<String, Object?>(),
  ];

  static Json _obj(Object? res) => res is Map ? res.cast<String, Object?>() : const {};

  @override
  Future<MyPoolsSummary> summary() async =>
      myPoolsSummaryFrom(_obj(await _api.rpc<Object?>('my_pools_summary', params: {'p_business_id': _businessId()})));

  @override
  Future<MyPool> myPool(String poolId) async {
    final pools = await _fetchMyPools();
    return pools.firstWhere((p) => p.pool.id == poolId, orElse: () => throw StateError('No pool $poolId'));
  }

  @override
  Future<List<PoolPayment>> payments(String seatId) async {
    final res = await _api.rpc<Object?>('pool_payments', params: {'p_seat_id': seatId});
    return poolPaymentsFrom(res is List ? res : const []);
  }

  /// `join_pool` (from a deal) or, with [shareSlug], `join_by_link`. The
  /// pledge sheet shows the pool terms next to the button, so tapping it
  /// accepts them (`p_accept_terms`).
  @override
  Future<JoinResult> join({required String dealId, String? poolId, required String paymentMethodId}) async {
    final res = await _api.rpc<Object?>(
      'join_pool',
      params: {
        'p_product_id': dealId,
        'p_business_id': _businessId(),
        'p_payment_method_id': paymentMethodId,
        'p_pool_id': ?poolId,
        'p_accept_terms': true,
      },
    );
    unawaited(_refreshAll());
    return joinResultFrom(_obj(res));
  }

  /// `join_by_link`: joins the pool behind an invite link. Not on
  /// [PoolsRepository]; the invite flow can call it on this class.
  Future<JoinResult> joinByLink({required String shareSlug, required String paymentMethodId}) async {
    final res = await _api.rpc<Object?>(
      'join_by_link',
      params: {
        'p_share_slug': shareSlug,
        'p_business_id': _businessId(),
        'p_payment_method_id': paymentMethodId,
        'p_accept_terms': true,
      },
    );
    unawaited(_refreshAll());
    return joinResultFrom(_obj(res));
  }

  @override
  Future<void> cancelPledge(String seatId) async {
    await _api.rpc<Object?>('cancel_pledge', params: {'p_seat_id': seatId});
    await _refreshAll();
  }

  @override
  Future<void> inviteByEmail(String poolId, String email) =>
      _api.rpc<Object?>('invite_to_pool', params: {'p_pool_id': poolId, 'p_email': email});

  @override
  Future<PoolOutlook> outlook(String poolId) async =>
      poolOutlookFrom(_obj(await _api.rpc<Object?>('pool_outlook', params: {'p_pool_id': poolId})));

  @override
  Future<LeaveQuote> leaveQuote(String seatId) async =>
      leaveQuoteFrom(_obj(await _api.rpc<Object?>('leave_quote', params: {'p_seat_id': seatId})));

  @override
  Future<void> giveNotice(String seatId) async {
    await _api.rpc<Object?>('give_notice', params: {'p_seat_id': seatId});
    await _refreshAll();
  }

  /// `withdraw_notice`. Not on [PoolsRepository] yet (no screen offers it).
  Future<void> withdrawNotice(String seatId) async {
    await _api.rpc<Object?>('withdraw_notice', params: {'p_seat_id': seatId});
    await _refreshAll();
  }

  /// `confirm_received`: the member says setup is done. Not on
  /// [PoolsRepository] yet (no screen offers it).
  Future<void> confirmReceived(String seatId) async {
    await _api.rpc<Object?>('confirm_received', params: {'p_seat_id': seatId});
  }
}
