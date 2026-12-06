import 'dart:async';

import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

/// Poolr Pro on Supabase: `profiles.is_pro` for the signed-in person, and
/// the `pro-checkout` / `pro-cancel` edge functions.
class SupabaseProRepository implements ProRepository {
  SupabaseProRepository(this._api, {required this._userId});

  final PoolrApi _api;
  final String Function() _userId;
  final _changed = StreamController<void>.broadcast();

  /// CONTRACT GAP: `profiles` has `is_pro` only (no `pro_status` or
  /// `pro_renews_at` yet) and isn't on realtime, so this reads once and again
  /// after [refresh], [checkout] and [cancel].
  @override
  Stream<bool> watchIsPro() {
    late final StreamController<bool> out;
    StreamSubscription<void>? changes;
    Future<void> load() async {
      try {
        final isPro = await _read();
        if (!out.isClosed) out.add(isPro);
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

  Future<bool> _read() async {
    final rows = await _api.select('profiles', columns: const ['is_pro'], eq: {'id': _userId()}, limit: 1);
    return rows.isNotEmpty && rows.first['is_pro'] == true;
  }

  /// Re-reads Pro status for every watcher (e.g. after Stripe's webhook
  /// has had time to mark the subscription paid).
  void refresh() => _changed.add(null);

  /// `pro-checkout`: the client secret for Stripe's PaymentSheet. Pro turns
  /// on when Stripe's webhook confirms payment, not when this returns, so
  /// call [refresh] after the sheet completes.
  Future<String> checkout() async {
    final json = await _api.invoke<Map<String, Object?>>('pro-checkout');
    return json['client_secret']! as String;
  }

  /// `pro-cancel`: Pro stays on until the returned end of the paid period.
  Future<DateTime?> cancel() async {
    final json = await _api.invoke<Map<String, Object?>>('pro-cancel');
    refresh();
    return switch (json['current_period_end']) {
      final String at => DateTime.tryParse(at)?.toUtc(),
      _ => null,
    };
  }
}
