import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

/// JSON -> model mapping for cards, card set-up and billing. Pure functions;
/// the repositories in this folder do the calls.
///
/// Card data is brand, last 4 and expiry only: nothing else about a card is
/// ever read (the Stripe ids stay in `private.payment_method_refs`).

/// `payment_methods` columns the app reads. `removed_at` is there because a
/// removed card stays readable (soft delete) and must be hidden.
// CONTRACT GAP: data-model.md doesn't list `payment_methods.removed_at`, but
// remove_payment_method only sets it, and RLS still returns the row.
const paymentMethodColumns = ['id', 'brand', 'last4', 'exp_month', 'exp_year', 'is_default', 'removed_at'];

/// `pool_seats` columns for "which card pays for which seat".
const seatCardColumns = ['id', 'payment_method_id', 'status'];

/// `charges` columns a member may read (the column grant hides `fee_minor`
/// and `vendor_minor`; never ask for them).
const chargeColumns = [
  'id',
  'seat_id',
  'pool_id',
  'kind',
  'amount_minor',
  'currency',
  'status',
  'invoice_number',
  'paid_at',
  'created_at',
];

/// Seat statuses that still use a card.
const _openSeatStatuses = {'pledged', 'active', 'notice'};

/// Charge statuses shown under "Paid", each with its VAT invoice.
const _paidStatuses = {'succeeded', 'partially_refunded'};

String _str(Object? v) => v is String ? v : '';

int _int(Object? v) => switch (v) {
  final int i => i,
  final num n => n.toInt(),
  final String s => int.tryParse(s) ?? 0,
  _ => 0,
};

/// ISO 8601 UTC -> DateTime (UTC). Null for anything else.
DateTime? parseTime(Object? v) => v is String ? DateTime.tryParse(v)?.toUtc() : null;

/// `*_minor` + `currency` -> Money.
Money moneyOf(Object? minor, Object? currency) => Money(_int(minor), _str(currency).toUpperCase());

/// `pool_seats.status` / `my_pools.seat_status` -> SeatStatus. Null for
/// seats that no longer use a card (left, removed, cancelled).
SeatStatus? seatStatusFromWire(Object? v) => switch (v) {
  'pledged' => SeatStatus.pledged,
  'active' => SeatStatus.active,
  'notice' => SeatStatus.leaving,
  'left' || 'removed' || 'cancelled' => SeatStatus.ended,
  _ => null,
};

/// `charges.kind` -> ChargeKind.
ChargeKind chargeKindFromWire(Object? v) => switch (v) {
  'one_off' => ChargeKind.oneOff,
  'leaver_month' => ChargeKind.leaverMonth,
  _ => ChargeKind.poolPeriod,
};

/// `my_pools` rows by seat id.
Map<String, Map<String, Object?>> myPoolsBySeat(Object? myPools) => {
  if (myPools is List)
    for (final p in myPools.whereType<Map<String, Object?>>())
      if (p['seat_id'] case final String id) id: p,
};

/// The open seats each card pays for, by card id: `pool_seats`
/// (id, payment_method_id, status) joined with `my_pools` for the product
/// name and today's price. Pledged seats have no price yet.
Map<String, List<CardUse>> cardUsesFrom(List<Map<String, Object?>> seats, Object? myPools) {
  final pools = myPoolsBySeat(myPools);
  final uses = <String, List<CardUse>>{};
  for (final s in seats) {
    final cardId = s['payment_method_id'];
    final seatId = s['id'];
    if (cardId is! String || seatId is! String || !_openSeatStatuses.contains(s['status'])) continue;
    final pool = pools[seatId];
    final status = seatStatusFromWire(pool?['seat_status'] ?? s['status']) ?? SeatStatus.active;
    uses
        .putIfAbsent(cardId, () => [])
        .add(
          CardUse(
            seatId: seatId,
            productName: _str(pool?['product_name']),
            status: status,
            price: status == SeatStatus.pledged || pool == null
                ? null
                : moneyOf(pool['price_now_minor'], pool['currency']),
          ),
        );
  }
  return uses;
}

/// `payment_methods` rows -> cards, removed cards left out, default first.
List<PaymentMethod> paymentMethodsFromRows(
  List<Map<String, Object?>> rows, {
  Map<String, List<CardUse>> uses = const {},
}) {
  final cards = [
    for (final r in rows)
      if (r['removed_at'] == null && r['id'] is String)
        PaymentMethod(
          id: r['id']! as String,
          brand: _str(r['brand']).toLowerCase(),
          last4: _str(r['last4']),
          expMonth: _int(r['exp_month']),
          expYear: _int(r['exp_year']),
          isDefault: r['is_default'] == true,
          usedFor: uses[r['id']] ?? const [],
        ),
  ];
  return [...cards.where((c) => c.isDefault), ...cards.where((c) => !c.isDefault)];
}

/// `stripe-setup-intent` -> CardSetup.
CardSetup cardSetupFromJson(Object? json) {
  final m = json is Map ? json : const <String, Object?>{};
  final secret = m['client_secret'];
  if (secret is! String || secret.isEmpty) {
    throw const PoolrRpcException(PoolrRpcException.unknown);
  }
  return CardSetup(clientSecret: secret, customerId: _str(m['customer_id']), ephemeralKey: _str(m['ephemeral_key']));
}

/// A paid `charges` row -> PaidCharge, or null if it isn't paid.
/// [vendorNames] comes from `my_pools` by seat id.
PaidCharge? paidChargeFromRow(Map<String, Object?> row, Map<String, String> vendorNames) {
  final paidAt = parseTime(row['paid_at']);
  final id = row['id'];
  if (id is! String || paidAt == null || !_paidStatuses.contains(row['status'])) return null;
  return PaidCharge(
    chargeId: id,
    // CONTRACT GAP: charges carry no vendor name; my_pools only lists open
    // seats, so a charge for a pool the business has left shows its invoice
    // number instead (billing_overview would fix this).
    vendorName: vendorNames[row['seat_id']] ?? _str(row['invoice_number']),
    amount: moneyOf(row['amount_minor'], row['currency']),
    paidAt: paidAt,
    invoiceNumber: _str(row['invoice_number']),
    kind: chargeKindFromWire(row['kind']),
    // CONTRACT GAP: no "first charge at a lower price" flag on charges.
  );
}

/// Paid charges, newest first.
List<PaidCharge> paidChargesFrom(List<Map<String, Object?>> rows, Map<String, String> vendorNames) =>
    [for (final r in rows) ?paidChargeFromRow(r, vendorNames)]..sort((a, b) => b.paidAt.compareTo(a.paidAt));

/// "Coming up": one line per open seat from `my_pools`, with the seat's
/// card. Pledged seats have no date yet and sort last.
List<UpcomingCharge> upcomingFrom(Object? myPools, Map<String, PaymentCard> cardBySeat) {
  final list = [
    for (final p in myPoolsBySeat(myPools).values)
      if (_openSeatStatuses.contains(p['seat_status']))
        UpcomingCharge(
          seatId: p['seat_id']! as String,
          vendorName: _str(p['vendor_name']),
          amount: moneyOf(p['price_now_minor'], p['currency']),
          dueAt: p['seat_status'] == 'pledged' ? null : parseTime(p['next_bill_at']),
          card: cardBySeat[p['seat_id']],
        ),
  ];
  list.sort((a, b) {
    final (x, y) = (a.dueAt, b.dueAt);
    if (x == null || y == null) return x == null ? (y == null ? 0 : 1) : -1;
    return x.compareTo(y);
  });
  return list;
}

/// The card each seat pays with (brand and last 4 only).
Map<String, PaymentCard> cardBySeatFrom(List<Map<String, Object?>> seats, List<PaymentMethod> cards) {
  final byId = {for (final c in cards) c.id: c.card};
  return {
    for (final s in seats)
      if (s['id'] case final String seatId)
        if (byId[s['payment_method_id']] case final PaymentCard card) seatId: card,
  };
}

/// Spent in [year] (UTC, as the server counts the year): succeeded charges
/// paid that year.
// CONTRACT GAP: no spent_this_year_minor; summed here from the charges the
// member can read.
Money spentInYear(List<Map<String, Object?>> charges, int year, String currency) {
  var minor = 0;
  for (final c in charges) {
    final paidAt = parseTime(c['paid_at']);
    if (c['status'] == 'succeeded' && paidAt != null && paidAt.year == year && c['currency'] == currency) {
      minor += _int(c['amount_minor']);
    }
  }
  return Money(minor, currency);
}

/// The currency of `my_pools_summary`, or the first charge's, or GBP.
String summaryCurrency(Object? summary, List<Map<String, Object?>> charges) {
  final fromSummary = summary is Map ? _str(summary['currency']) : '';
  if (fromSummary.isNotEmpty) return fromSummary.toUpperCase();
  for (final c in charges) {
    final cur = _str(c['currency']);
    if (cur.isNotEmpty) return cur.toUpperCase();
  }
  return 'GBP';
}

/// Card RPC errors -> the exceptions the screens handle. Switches on the
/// contract code, never on text. Anything else is returned unchanged.
Object mapCardError(Object error) => switch (error) {
  PoolrRpcException(code: PaymentMethodException.cardInUse) => const PaymentMethodException(
    PaymentMethodException.cardInUse,
  ),
  PoolrRpcException(code: ReauthRequiredException.code) => const ReauthRequiredException(),
  _ => error,
};

/// Billing errors: REAUTH_REQUIRED by type; the rest unchanged.
Object mapBillingError(Object error) => switch (error) {
  PoolrRpcException(code: ReauthRequiredException.code) => const ReauthRequiredException(),
  _ => error,
};

/// True if [link] may be opened: https on one of [hosts] (the app's own
/// host or the Supabase project's).
bool isTrustedLink(String? link, Set<String> hosts) {
  final uri = link == null ? null : Uri.tryParse(link);
  return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty && hosts.contains(uri.host);
}
