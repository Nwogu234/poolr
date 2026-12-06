import 'dart:async';

import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import 'connect_mapper.dart';

/// Start a pool (board 10) and Connect pools on Supabase
/// (docs/contract/api-contract.md "Connect pools", `start-pool-search`).
class SupabaseConnectRepository implements ConnectRepository {
  SupabaseConnectRepository(
    this._api, {
    required this._businessId,
    this.pollEvery = const Duration(seconds: 30),
    this.vendorListMaxAge = const Duration(minutes: 5),
    this._clock = DateTime.now,
  });

  final PoolrApi _api;
  final String Function() _businessId;
  final DateTime Function() _clock;

  /// Connect pools have no realtime channel: `connect_pool` is polled this
  /// often while a page watches it.
  final Duration pollEvery;

  /// How long the Poolr vendor list for [lookupVendor] is reused.
  final Duration vendorListMaxAge;

  /// Share slugs learnt from `start_connect_pool` or a link, by pool id.
  final _slugs = <String, String>{};

  /// Ids whose page should re-read now (after join, ask, leave, comment).
  final _refresh = StreamController<String>.broadcast();

  Future<List<(String, String)>>? _vendors;
  DateTime? _vendorsAt;

  static final _uuid = RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');

  @override
  Future<List<PoolSuggestion>> suggest(String need) async {
    final query = need.trim();
    if (query.isEmpty) return const [];
    final Map<String, Object?> json;
    try {
      json = await _api.invoke<Map<String, Object?>>('start-pool-search', body: {'query': query});
    } on PoolrRpcException {
      // Suggestions are optional on board 10: show none rather than fail.
      return const [];
    }
    _recordSearch(query, searchResultCount(json));
    // `suggestion: 'connect_pool'` isn't used: the vendor field below
    // already offers a Connect pool for a vendor that isn't on Poolr.
    return poolSuggestionsFromJson(json);
  }

  /// `record_search` (the contract's "Members:" line and the migration;
  /// the `log_search` row in "Deals and pools" names no deployed RPC).
  /// Fire-and-forget: never blocks the search or shows an error.
  void _recordSearch(String query, int results) {
    unawaited(
      Future<void>(() => _api.rpc<Object?>('record_search', params: {'p_query': query, 'p_results': results}))
          .catchError((Object _) {}),
    );
  }

  @override
  Future<VendorLookup> lookupVendor(String name) async {
    final trimmed = name.trim();
    final key = vendorKey(trimmed);
    if (key.isEmpty) return VendorLookup(name: trimmed);
    // CONTRACT GAP: no "is this vendor on Poolr?" RPC. Match the vendor
    // names of live deals (`deals_v`, readable by anyone) with the same
    // rule `start_connect_pool` uses to refuse vendors already on Poolr.
    try {
      for (final (productId, vendorName) in await _vendorList()) {
        if (vendorKey(vendorName) == key) return VendorLookup(name: trimmed, dealId: productId);
      }
    } on PoolrRpcException {
      // Unknown: treat as not on Poolr; start_connect_pool still refuses
      // a vendor that is (WRONG_STATE).
    }
    return VendorLookup(name: trimmed);
  }

  Future<List<(String, String)>> _vendorList() {
    final at = _vendorsAt;
    final cached = _vendors;
    if (cached != null && at != null && _clock().difference(at) <= vendorListMaxAge) return cached;
    _vendorsAt = _clock();
    final fresh = _api
        .select('deals_v', columns: const ['product_id', 'vendor_name'])
        .then(
          (rows) => [
            for (final r in rows)
              if ((r['product_id'], r['vendor_name']) case (final String id, final String vendor)) (id, vendor),
          ],
        );
    _vendors = fresh;
    // A failed read isn't kept: the next lookup tries again.
    unawaited(fresh.then((_) {}, onError: (Object _) => _vendors = null));
    return fresh;
  }

  @override
  Future<String> start(String vendorName) async {
    try {
      final json = await _api.rpc<Map<String, Object?>>(
        'start_connect_pool',
        params: {
          'p_vendor_name': vendorName.trim(),
          'p_vendor_website': null,
          'p_product_name': null,
          'p_business_id': _businessId(),
        },
      );
      final id = json['connect_pool_id']! as String;
      if (json['share_slug'] case final String slug) _slugs[id] = slug;
      return id;
    } on PoolrRpcException catch (e) {
      throw _connectError(e);
    }
  }

  @override
  Stream<ConnectPool> watch(String id) {
    late final StreamController<ConnectPool> out;
    Timer? timer;
    StreamSubscription<String>? kicks;
    var hasValue = false;
    var loading = false;

    Future<void> load() async {
      if (loading) return;
      loading = true;
      try {
        final pool = await fetch(id);
        hasValue = true;
        if (!out.isClosed) out.add(pool);
      } on Object catch (e, s) {
        // A failed poll keeps the last answer on screen; only the first
        // read reports its error.
        if (!hasValue && !out.isClosed) out.addError(e, s);
      } finally {
        loading = false;
      }
    }

    out = StreamController<ConnectPool>(
      onListen: () {
        unawaited(load());
        timer = Timer.periodic(pollEvery, (_) => unawaited(load()));
        kicks = _refresh.stream.where((k) => k == id).listen((_) => unawaited(load()));
      },
      onCancel: () async {
        timer?.cancel();
        await kicks?.cancel();
        unawaited(out.close());
      },
    );
    return out.stream;
  }

  /// One `connect_pool` read, by id or by share slug (`/connect/<slug>`).
  Future<ConnectPool> fetch(String idOrSlug) async {
    final bySlug = !_uuid.hasMatch(idOrSlug);
    final json = await _api.rpc<Map<String, Object?>>(
      'connect_pool',
      params: bySlug ? {'p_share_slug': idOrSlug} : {'p_connect_pool_id': idOrSlug},
    );
    final pool = connectPoolFromJson(json, id: idOrSlug, shareSlug: bySlug ? idOrSlug : _slugs[idOrSlug]);
    if (pool.shareSlug.isNotEmpty) _slugs[pool.id] = pool.shareSlug;
    return pool;
  }

  @override
  Future<void> join(String id) async {
    try {
      await _api.rpc<Object?>('join_connect_pool', params: {'p_connect_pool_id': id, 'p_business_id': _businessId()});
    } on PoolrRpcException catch (e) {
      throw _connectError(e);
    }
    _refresh.add(id);
  }

  /// `leave_connect_pool`. No screen offers it yet.
  Future<void> leave(String id) async {
    await _api.rpc<Object?>('leave_connect_pool', params: {'p_connect_pool_id': id, 'p_business_id': _businessId()});
    _refresh.add(id);
  }

  /// `post_connect_comment` (members). No screen offers it yet. Card and
  /// bank details are refused with `COMMENT_HAS_PAYMENT_DETAILS`, as for
  /// pool comments; returns the new comment's id.
  Future<String> postComment(String id, String body, {String? parentId}) async {
    final Map<String, Object?> json;
    try {
      json = await _api.rpc<Map<String, Object?>>(
        'post_connect_comment',
        params: {'p_connect_pool_id': id, 'p_body': body, 'p_parent_id': parentId},
      );
    } on PoolrRpcException catch (e) {
      throw switch (e.code) {
        CommentException.hasPaymentDetails => const CommentException(CommentException.hasPaymentDetails),
        CommentException.rateLimited => const CommentException(CommentException.rateLimited),
        _ => e,
      };
    }
    _refresh.add(id);
    return json['comment_id']! as String;
  }

  @override
  Future<void> askToInvite(String id, {String? email}) async {
    try {
      // The answer is {ok, asks}; it never says whether an email went out,
      // and nothing here would show it if it did.
      await _api.rpc<Object?>(
        'invite_vendor_to_poolr',
        params: {'p_connect_pool_id': id, 'p_business_id': _businessId(), if (email != null) 'p_email': email.trim()},
      );
    } on PoolrRpcException catch (e) {
      throw switch (e.code) {
        VendorInviteException.invalidInput => const VendorInviteException(VendorInviteException.invalidInput),
        VendorInviteException.rateLimited => const VendorInviteException(VendorInviteException.rateLimited),
        _ => e,
      };
    }
    _refresh.add(id);
  }

  static Exception _connectError(PoolrRpcException e) => switch (e.code) {
    'PRO_REQUIRED' => const ProRequiredException(),
    ConnectPoolException.invalidName => const ConnectPoolException(ConnectPoolException.invalidName),
    ConnectPoolException.wrongState => const ConnectPoolException(ConnectPoolException.wrongState),
    ConnectPoolException.rateLimited => const ConnectPoolException(ConnectPoolException.rateLimited),
    ConnectPoolException.poolFull => const ConnectPoolException(ConnectPoolException.poolFull),
    _ => e,
  };
}
