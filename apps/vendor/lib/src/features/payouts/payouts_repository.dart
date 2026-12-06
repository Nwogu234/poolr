import 'package:poolr_supabase/poolr_supabase.dart';

import '../../data/backend.dart';
import 'payouts_data.dart';

/// Reads the Payouts page from `vendor_payouts` and records "Mark setup
/// done" with `confirm_setup`.
class PayoutsRepository {
  const PayoutsRepository(this._api);

  final PoolrApi _api;

  /// Owner and finance only: the backend answers NOT_ALLOWED for support.
  Future<PayoutsData> load(VendorMembership vendor) async {
    final json = await _api.rpc<Map<String, dynamic>>('vendor_payouts', params: {'p_vendor_id': vendor.vendorId});
    return payoutsFromJson(json, accountHolder: vendor.businessName, fallbackCurrency: vendor.currency);
  }

  /// The vendor says this member's setup is done (owner and support).
  Future<void> confirmSetup(String seatId) => _api.rpc<Object?>('confirm_setup', params: {'p_seat_id': seatId});
}

Map<String, dynamic>? _map(Object? v) => v is Map ? v.cast<String, dynamic>() : null;

int _int(Object? v) => v is num ? v.toInt() : 0;

/// A timestamp, in local time.
DateTime? _time(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;

/// A calendar date ("2025-12-09"), kept as that day whatever the time zone.
DateTime? _date(Object? v) {
  if (v is! String) return null;
  final d = DateTime.tryParse(v.length >= 10 ? v.substring(0, 10) : v);
  return d == null ? null : DateTime(d.year, d.month, d.day);
}

/// Maps `vendor_payouts()` into the page's view model. [accountHolder] is
/// the business the bank account belongs to (one business, one bank
/// account).
PayoutsData payoutsFromJson(Map<String, dynamic> j, {required String accountHolder, String fallbackCurrency = 'GBP'}) {
  final pausedUntil = _time(j['payouts_paused_until']);

  final rawRows = [for (final r in (j['rows'] as List?) ?? const []) ?_map(r)];
  final rows = <PayoutRow>[];
  for (final r in rawRows) {
    final date = _date(r['date']);
    final id = r['payout_id'] as String?;
    if (date == null || id == null) continue;
    final held = r['held'] == true;
    final status = switch (r['status']) {
      'paid' => PayoutStatus.paid,
      'sent' => PayoutStatus.sent,
      // TODO(contract): `held` doesn't say why a payout is held (delivery,
      // problem report or finance); the board only has "Held until delivery".
      'scheduled' when held => PayoutStatus.heldUntilDelivery,
      'scheduled' => PayoutStatus.scheduled,
      // TODO(contract): a failed payout has no pill on the board; shown as Paused.
      _ => PayoutStatus.paused,
    };
    rows.add(
      PayoutRow(
        id: id,
        scheduledFor: date,
        // TODO(contract): the backend sends "Payout" for every row, not
        // "6 pools, December billing".
        description: (r['description'] as String?) ?? 'Payout',
        membersPaidMinor: _int(r['members_paid_minor']),
        feeMinor: _int(r['fee_minor']),
        reserveMinor: _int(r['reserve_minor']),
        amountMinor: _int(r['you_receive_minor']),
        status: status,
      ),
    );
  }

  // Upcoming payouts first (soonest first), then past ones (newest first).
  final upcoming = rows.where((r) => r.status != PayoutStatus.paid).toList()
    ..sort((a, b) => a.scheduledFor.compareTo(b.scheduledFor));
  final past = rows.where((r) => r.status == PayoutStatus.paid).toList()
    ..sort((a, b) => b.scheduledFor.compareTo(a.scheduledFor));

  // A bank change pauses payouts for a few days. Payouts are at least a
  // week apart, so only the next scheduled one can fall in that window.
  if (pausedUntil != null) {
    final i = upcoming.indexWhere((r) => r.status == PayoutStatus.scheduled);
    if (i >= 0 && !upcoming[i].scheduledFor.isAfter(pausedUntil)) {
      upcoming[i] = upcoming[i].withStatus(PayoutStatus.paused);
    }
  }

  final feePct = rawRows.map((r) => r['fee_pct']).whereType<num>().firstOrNull;

  final bankJson = _map(j['bank']);
  final bankName = bankJson?['bank_name'] as String?;
  final last4 = bankJson?['last4'] as String?;
  final bank = (bankName == null || last4 == null)
      ? null
      : PayoutBankAccount(
          bankName: bankName,
          last4: last4,
          // TODO(contract): `bank` has no account holder; the business name stands in.
          accountHolder: accountHolder,
          // TODO(contract): no "verified" flag; a new account is being checked while payouts are paused.
          verified: pausedUntil == null,
        );

  final heldJson = _map(j['held_until_delivery']);
  final item = [for (final i in (heldJson?['items'] as List?) ?? const []) ?_map(i)].firstOrNull;
  final joinedOn = _time(item?['joined_at']);
  final seatId = item?['seat_id'] as String?;
  final hold = (item == null || joinedOn == null || seatId == null)
      ? null
      : DeliveryHold(
          seatId: seatId,
          memberName: (item['business_name'] as String?) ?? '',
          poolName: (item['pool_label'] as String?) ?? '',
          poolId: (item['pool_id'] as String?) ?? '',
          joinedOn: joinedOn,
          amountMinor: _int(item['amount_minor']),
        );

  final protection = _int(j['protection_reserve_minor']);
  final nvr = _map(j['new_vendor_reserve']);
  final releaseOn = _time(nvr?['release_at']);
  final pct = nvr?['pct'];
  final newVendorReserve = (releaseOn == null || pct is! num)
      ? null
      // The new vendor share goes into the same reserve as strike holds,
      // so `protection_reserve_minor` is what is held so far.
      : NewVendorReserve(reserveBps: (pct * 100).round(), heldMinor: protection, releaseOn: releaseOn);

  final currency =
      rawRows.map((r) => r['currency']).whereType<String>().firstOrNull ??
      _map(j['next'])?['currency'] as String? ??
      fallbackCurrency;

  return PayoutsData(
    currency: currency,
    feeBps: feePct == null ? null : (feePct * 100).round(),
    payouts: [...upcoming, ...past],
    bankAccount: bank,
    protectionReserveMinor: protection,
    // TODO(contract): vendor_payouts has no strike count; nothing in the
    // reserve is read as "no strikes".
    strikeCount: protection == 0 ? 0 : 1,
    heldUntilDeliveryMinor: _int(heldJson?['amount_minor']),
    heldByProblemReportsMinor: _int(j['held_by_problem_reports_minor']),
    hold: hold,
    newVendorReserve: newVendorReserve,
    pausedUntil: pausedUntil,
  );
}
