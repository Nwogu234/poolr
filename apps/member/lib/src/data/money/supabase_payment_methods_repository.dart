import 'dart:async';

import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import 'money_mapper.dart';

/// Saved cards from `payment_methods` (brand, last 4, expiry, default; the
/// card itself stays with Stripe), with the open seats each card pays for
/// (`pool_seats.payment_method_id` + `my_pools`).
///
/// [watchPaymentMethods] reads again after every change made here, on any
/// realtime event for `payment_methods`, and every [pollEvery] while
/// someone is watching, so a card added through Stripe shows up once the
/// webhook has saved it.
// CONTRACT GAP: `payment_methods` is not in the `supabase_realtime`
// publication (only reviewed tables are), so the realtime subscription alone
// never sees the webhook's insert; the poll covers it until a narrow
// broadcast exists.
class SupabasePaymentMethodsRepository implements PaymentMethodsRepository {
  SupabasePaymentMethodsRepository(this._api, {required this.businessId, this.pollEvery = const Duration(seconds: 5)});

  final PoolrApi _api;

  /// The signed-in business, or null when there is none.
  final Future<String?> Function() businessId;

  /// How often to read again while watched; null turns polling off.
  final Duration? pollEvery;

  final _changed = StreamController<void>.broadcast();

  /// Reads the business's cards once (default first).
  Future<List<PaymentMethod>> fetch() async {
    final id = await businessId();
    if (id == null) return const [];
    // Future.wait (not a record's .wait) so the first error arrives as itself.
    final got = await Future.wait<Object?>([
      _api.select('payment_methods', columns: paymentMethodColumns, eq: {'business_id': id}),
      _api.select('pool_seats', columns: seatCardColumns, eq: {'business_id': id}),
      _api.rpc<Object?>('my_pools', params: {'p_business_id': id}),
    ]);
    final rows = got[0]! as List<Map<String, Object?>>;
    final seats = got[1]! as List<Map<String, Object?>>;
    return paymentMethodsFromRows(rows, uses: cardUsesFrom(seats, got[2]));
  }

  @override
  Stream<List<PaymentMethod>> watchPaymentMethods() {
    late final StreamController<List<PaymentMethod>> out;
    final subs = <StreamSubscription<Object?>>[];
    Timer? timer;
    var latest = 0;

    Future<void> load() async {
      final ticket = ++latest;
      try {
        final cards = await fetch();
        if (ticket == latest && !out.isClosed) out.add(cards);
      } on Object catch (e, st) {
        if (ticket == latest && !out.isClosed) out.addError(mapCardError(e), st);
      }
    }

    out = StreamController<List<PaymentMethod>>(
      onListen: () async {
        unawaited(load());
        subs.add(_changed.stream.listen((_) => load()));
        final every = pollEvery;
        if (every != null) timer = Timer.periodic(every, (_) => load());
        final id = await businessId();
        if (id == null || out.isClosed) return;
        // Realtime is only a nudge to read again with named columns; its
        // first emission is the rows we already read.
        subs.add(
          _api
              .stream('payment_methods', primaryKey: const ['id'], eqColumn: 'business_id', eqValue: id)
              .skip(1)
              .listen((_) => load(), onError: (Object _) {}),
        );
      },
      onCancel: () async {
        timer?.cancel();
        for (final s in subs) {
          await s.cancel();
        }
        await out.close();
      },
    );
    return out.stream;
  }

  /// `remove_payment_method`. CARD_IN_USE -> [PaymentMethodException];
  /// REAUTH_REQUIRED -> [ReauthRequiredException].
  @override
  Future<void> remove(String paymentMethodId) =>
      _call('remove_payment_method', {'p_payment_method_id': paymentMethodId});

  /// `set_default_payment_method` (owner only; REAUTH_REQUIRED).
  @override
  Future<void> setDefault(String paymentMethodId) =>
      _call('set_default_payment_method', {'p_payment_method_id': paymentMethodId});

  /// `change_seat_card`: moves one seat to another card; a failed payment on
  /// that seat is retried at once. Not on [PaymentMethodsRepository] yet (no
  /// screen offers it).
  Future<void> changeSeatCard({required String seatId, required String paymentMethodId}) =>
      _call('change_seat_card', {'p_seat_id': seatId, 'p_payment_method_id': paymentMethodId});

  Future<void> _call(String rpc, Map<String, Object?> params) async {
    try {
      await _api.rpc<Object?>(rpc, params: params);
    } on Object catch (e, st) {
      Error.throwWithStackTrace(mapCardError(e), st);
    }
    _changed.add(null);
  }
}
