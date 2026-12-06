import 'dart:async';

import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import 'evidence_storage.dart';
import 'problems_mapper.dart';

/// [DisputesRepository] on Supabase. Reads the business's own `disputes`
/// and their `dispute_events` with named columns, writes only through
/// `add_dispute_message`, and re-reads when the `dispute:{id}` realtime
/// channel (`dispute_events`) changes for an unsettled case.
class SupabaseDisputesRepository implements DisputesRepository {
  SupabaseDisputesRepository(this._api, {required this._businessId, required this._userId, EvidenceStorage? evidence})
    : _evidence = evidence ?? EvidenceStorage(_api);

  final PoolrApi _api;
  final String Function() _businessId;
  final String Function() _userId;
  final EvidenceStorage _evidence;

  /// Fires after this app writes, so open watchers re-read at once.
  final _changes = StreamController<void>.broadcast();

  @override
  Stream<List<Dispute>> watchDisputes() {
    final subs = <String, StreamSubscription<void>>{};
    StreamSubscription<void>? changesSub;
    var active = true;
    var generation = 0;
    late final StreamController<List<Dispute>> out;

    Future<void> reload() async {
      final mine = ++generation;
      try {
        final disputes = await _load();
        if (!active || mine != generation) return;
        out.add(disputes);
        for (final d in disputes) {
          if (d.status.isSettled || subs.containsKey(d.id)) continue;
          subs[d.id] = _api
              .stream('dispute_events', primaryKey: const ['id'], eqColumn: 'dispute_id', eqValue: d.id)
              .skip(1) // the first emission is the rows just read
              .listen((_) => reload(), onError: (Object _) {});
        }
      } on PoolrRpcException catch (e, s) {
        if (active && mine == generation) out.addError(DisputeException(e.code), s);
      } on Exception catch (e, s) {
        if (active && mine == generation) out.addError(e, s);
      }
    }

    out = StreamController<List<Dispute>>(
      onListen: () {
        changesSub = _changes.stream.listen((_) => reload());
        unawaited(reload());
      },
      onCancel: () async {
        active = false;
        await changesSub?.cancel();
        await Future.wait([for (final s in subs.values) s.cancel()]);
        subs.clear();
      },
    );
    return out.stream;
  }

  @override
  Future<void> addMessage(String disputeId, String body, {List<String> evidencePaths = const []}) async {
    final userId = _userId();
    // Only ever send the member's own uploads.
    if (evidencePaths.any((p) => !EvidencePaths.isOwn(userId, p))) throw const DisputeException('NOT_ALLOWED');
    try {
      await _api.rpc<Object?>(
        'add_dispute_message',
        params: {
          'p_dispute_id': disputeId,
          'p_body': body,
          if (evidencePaths.isNotEmpty) 'p_evidence_paths': evidencePaths,
        },
      );
    } on PoolrRpcException catch (e) {
      throw DisputeException(e.code);
    }
    _changes.add(null);
  }

  /// A short-lived signed link to view a proof file listed on a case.
  /// Not on [DisputesRepository] yet: the screen only counts the files.
  Future<String> evidenceUrl(String path) => _evidence.signedUrl(path);

  // escalate_dispute, withdraw_dispute and accept_vendor_offer are in the
  // contract but not on DisputesRepository (the screen has no buttons for
  // them yet), so they are not wired here.

  Future<List<Dispute>> _load() async {
    final rows = await _api.select(
      'disputes',
      columns: disputeColumns,
      eq: {'business_id': _businessId(), 'kind': 'member_problem'},
      orderBy: 'created_at',
      descending: true,
    );
    if (rows.isEmpty) return const [];
    final events = await Future.wait([for (final r in rows) _events('${r['id']}')]);
    final extras = await _extras(rows);
    return [
      for (var i = 0; i < rows.length; i++)
        disputeFromJson(
          rows[i],
          extras: extras['${rows[i]['pool_id']}'] ?? (vendorName: '', currency: null),
          events: events[i],
        ),
    ];
  }

  Future<List<DisputeEvent>> _events(String disputeId) async {
    final rows = await _api.select(
      'dispute_events',
      columns: disputeEventColumns,
      eq: {'dispute_id': disputeId},
      orderBy: 'created_at',
    );
    return [for (final r in rows) ?disputeEventFromJson(r)];
  }

  /// Vendor name and currency per pool id.
  ///
  /// CONTRACT GAP: `disputes` carries neither. They come from `my_pools`;
  /// for a pool no longer listed there, the vendor name comes from `vendors`
  /// and the currency from the pool's product (if still readable).
  Future<Map<String, DisputeExtras>> _extras(List<Map<String, Object?>> rows) async {
    final out = <String, DisputeExtras>{};
    Object? mine;
    try {
      mine = await _api.rpc<Object?>('my_pools', params: {'p_business_id': _businessId()});
    } on PoolrRpcException {
      mine = null; // fall back to the per-pool reads below
    }
    if (mine is List) {
      for (final p in mine.whereType<Map<Object?, Object?>>()) {
        out['${p['pool_id']}'] = (vendorName: p['vendor_name'] as String? ?? '', currency: p['currency'] as String?);
      }
    }
    final missing = <String, String>{
      for (final r in rows)
        if (!out.containsKey('${r['pool_id']}')) '${r['pool_id']}': '${r['vendor_id']}',
    };
    await Future.wait([
      for (final MapEntry(key: poolId, value: vendorId) in missing.entries)
        () async {
          // Both helpers swallow their own failures.
          out[poolId] = (vendorName: await _vendorName(vendorId), currency: await _poolCurrency(poolId));
        }(),
    ]);
    return out;
  }

  Future<String> _vendorName(String vendorId) async {
    try {
      final rows = await _api.select(
        'vendors',
        columns: const ['id', 'trading_name', 'business_name'],
        eq: {'id': vendorId},
        limit: 1,
      );
      if (rows.isEmpty) return '';
      return (rows.first['trading_name'] as String?) ?? (rows.first['business_name'] as String?) ?? '';
    } on PoolrRpcException {
      return '';
    }
  }

  Future<String?> _poolCurrency(String poolId) async {
    try {
      final pools = await _api.select('pools', columns: const ['id', 'product_id'], eq: {'id': poolId}, limit: 1);
      if (pools.isEmpty) return null;
      final products = await _api.select(
        'products',
        columns: const ['id', 'currency'],
        eq: {'id': pools.first['product_id']},
        limit: 1,
      );
      return products.isEmpty ? null : products.first['currency'] as String?;
    } on PoolrRpcException {
      return null;
    }
  }
}
