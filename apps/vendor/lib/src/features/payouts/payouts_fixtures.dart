import 'package:poolr_supabase/poolr_supabase.dart';

/// The Payouts page states in the sample data.
enum PayoutsSample {
  /// Board V5: Payflow, an established vendor with no strikes.
  payflow,

  /// Not on the board (owner-approved): a vendor in its first 90 days, with
  /// 10% of each payout held in the new vendor reserve until 29 December.
  newVendor,

  /// Not on the board (owner-approved): the bank account was changed on
  /// 5 December, so payouts pause for 3 days while it is checked.
  bankPaused,
}

/// `vendor_payouts` for [sample], and `confirm_setup`.
void registerPayoutsFixtures(FakePoolrApi api, {PayoutsSample sample = PayoutsSample.payflow}) {
  api.onRpc('vendor_payouts', (_) => payoutsSampleJson(sample));
  api.onRpc('confirm_setup', (_) => {'ok': true});
}

// The board's payout dates ("Tue 9 Dec", "Tue 25 Nov") are Tuesdays in
// 2025, not in 2026 (the boards' clock, Saturday 5 December 2026, where
// 9 December is a Wednesday). Kept as drawn until the board is corrected.
const _rows = [
  ('po-1223', '2025-12-23', 'Leeds Salons pool, new member', 13600, 1360, 'scheduled', true),
  ('po-1216', '2025-12-16', '3 pools, December billing', 76000, 7600, 'scheduled', false),
  ('po-1209', '2025-12-09', '6 pools, December billing', 114000, 11400, 'sent', false),
  ('po-1125', '2025-11-25', '9 pools, November billing', 182400, 18240, 'paid', false),
];

/// Contract-shaped `vendor_payouts()` for [sample].
Map<String, Object?> payoutsSampleJson(PayoutsSample sample) {
  final newVendor = sample == PayoutsSample.newVendor;
  final paused = sample == PayoutsSample.bankPaused;
  int reserveOf(int paid, int fee) => newVendor ? (paid - fee) ~/ 10 : 0;
  final glowReserve = reserveOf(13600, 1360);
  return {
    'next': null,
    'after': null,
    'bank': paused ? {'bank_name': 'Lloyds', 'last4': '2093'} : {'bank_name': 'Barclays', 'last4': '4471'},
    'held_until_delivery': {
      'amount_minor': 12240 - glowReserve,
      'items': [
        {
          'seat_id': 'seat-glow-7',
          'pool_id': 'pool-7',
          'pool_label': 'Leeds Salons',
          'business_name': 'Glow Studio',
          'joined_at': '2026-12-02T10:00:00Z',
          'setup_due_at': '2026-12-09T10:00:00Z',
          'release_at': null,
          'amount_minor': 12240 - glowReserve,
        },
      ],
    },
    'held_by_problem_reports_minor': 0,
    // 10% of the £1,026.00 sent and the £1,641.60 paid so far.
    'protection_reserve_minor': newVendor ? 26676 : 0,
    'new_vendor_reserve': newVendor ? {'pct': 10.0, 'release_at': '2026-12-29T10:00:00Z'} : null,
    'payouts_paused_until': paused ? '2026-12-08T10:00:00Z' : null,
    'rows': [
      for (final (id, date, what, paid, fee, status, held) in _rows)
        {
          'payout_id': id,
          'date': date,
          'description': what,
          'members_paid_minor': paid,
          'fee_minor': fee,
          'fee_pct': 10.0,
          'reserve_minor': reserveOf(paid, fee),
          'you_receive_minor': paid - fee - reserveOf(paid, fee),
          'currency': 'GBP',
          // The bank change caught the 9 December payout before it was sent.
          'status': paused && id == 'po-1209' ? 'scheduled' : status,
          'held': held,
        },
    ],
  };
}
