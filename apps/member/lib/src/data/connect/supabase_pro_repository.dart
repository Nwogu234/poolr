import 'dart:async';

import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import 'pro_mapper.dart';

/// Poolr Pro on Supabase: `profiles.is_pro`, `pro_status` and
/// `pro_renews_at` for the signed-in person, and the `pro-checkout` /
/// `pro-cancel` edge functions (Backend PR 64).
class SupabaseProRepository implements ProRepository {
  SupabaseProRepository(this._api, {required this._userId});

  final PoolrApi _api;
  final String Function() _userId;
  final _changed = StreamController<void>.broadcast();

  /// `profiles` isn't on realtime, so this reads once and again after
  /// [refresh] and [cancel].
  @override
  Stream<bool> watchIsPro() {
    late final StreamController<bool> out;
    StreamSubscription<void>? changes;
    Future<void> load() async {
      try {
        final s = await status();
        if (!out.isClosed) out.add(s.isPro);
      } on Object catch (e, s) {
        if (!out.isClosed) out.addError(e, s);
      }
    }

    out = StreamController<bool>(
      onListen: () {
        changes = _changed.stream.listen((_) => unawaited(load()));
        unawaited(load());
      },
      onCancel: () async {
        await changes?.cancel();
        unawaited(out.close());
      },
    );
    return out.stream;
  }

  @override
  Future<ProStatus> status() async {
    final rows = await _api.select('profiles', columns: proProfileColumns, eq: {'id': _userId()}, limit: 1);
    return proStatusFromRow(rows.isEmpty ? null : rows.first);
  }

  /// Re-reads Pro status for every watcher (e.g. after Stripe's webhook
  /// has had time to mark the subscription paid).
  @override
  void refresh() => _changed.add(null);

  /// `pro-checkout` with `{}`: client secret, ephemeral key and customer for
  /// Stripe's PaymentSheet. Pro turns on when Stripe's webhook confirms the
  /// payment, not when this returns: poll [status] after the sheet.
  @override
  Future<ProCheckout> checkout() async {
    try {
      return proCheckoutFromJson(await _api.invoke<Object?>('pro-checkout'));
    } on Object catch (e, st) {
      Error.throwWithStackTrace(mapProError(e), st);
    }
  }

  /// `pro-cancel` with `{}`: Pro stays on until the returned `pro_renews_at`.
  @override
  Future<DateTime?> cancel() async {
    try {
      final ends = proCancelFromJson(await _api.invoke<Object?>('pro-cancel'));
      refresh();
      return ends;
    } on Object catch (e, st) {
      Error.throwWithStackTrace(mapProError(e), st);
    }
  }
}
