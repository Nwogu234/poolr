import 'package:poolr_supabase/poolr_supabase.dart';

/// `vendor_dashboard` answered with boards V2 and M2's sample data.
void registerDashboardFixtures(FakePoolrApi api) {
  api.onRpc('vendor_dashboard', (_) => sampleDashboardJson());
}

/// Contract-shaped `vendor_dashboard` for Payflow Ltd as boards V2 and M2
/// draw it (Saturday 5 December 2026, 7pm). Times are written from local
/// board times so the "asked 9 hrs ago" copy holds in any time zone.
Map<String, dynamic> sampleDashboardJson() => {
  'grade': 'good',
  'score': 74,
  'next_grade': {
    'grade': 'outstanding',
    'at_score': 85,
    'points_needed': 11,
    'tip':
        "Your biggest win is support. Reply to members within 4 hours, like other Good vendors do, and you'd "
        'gain about 8 points.',
    'perks': ['fee drops from 10% to 7%', 'payouts in 2 days', 'top placement'],
  },
  'fee_bps': 1000,
  'renewals': {'renewed': 28, 'total': 31, 'pct': 90, 'platform_pct': 81},
  'first_reply_hours': {'value': 22},
  // The board counts payroll runs; the live backend says 'set-ups'.
  'on_time': {'delivered': 186, 'total': 186, 'unit_label': 'payroll runs'},
  'strikes': {'count': 0, 'clean_since': _utc(DateTime(2026, 3, 14))},
  'pools_needing_you': [
    {
      'pool_id': 'pool-3',
      'label': 'Bright Dental pool',
      'seats_now': 2,
      'max_seats': 5,
      'start_at': 3,
      'status': 'forming',
      'asked_at': null,
      'renews_at': null,
    },
    {
      'pool_id': 'pool-7',
      'label': 'Leeds Salons pool',
      'seats_now': 4,
      'max_seats': 5,
      'start_at': 3,
      'status': 'question_waiting',
      'asked_at': _utc(DateTime(2026, 12, 5, 10)),
      'renews_at': null,
    },
    {
      'pool_id': 'pool-5',
      'label': 'Harrogate Vets pool',
      'seats_now': 5,
      'max_seats': 5,
      'start_at': 3,
      'status': 'renewing',
      'asked_at': null,
      'renews_at': _utc(DateTime(2026, 12, 19, 9)),
    },
  ],
  // The boards print "Tue 9 / Tue 16 December", which are Tuesdays in 2025
  // (payout day is Tuesday). Kept as drawn, like the Payouts page.
  'next_payouts': [
    {'scheduled_for': '2025-12-09', 'amount_minor': 102600, 'currency': 'GBP'},
    {'scheduled_for': '2025-12-16', 'amount_minor': 68400, 'currency': 'GBP'},
  ],
  'todos': [
    {
      'kind': 'reply',
      'pool_id': 'pool-7',
      'comment_id': 'comment-glow-7',
      'title': 'Reply to Glow Studio',
      'due_at': _utc(DateTime(2026, 12, 6, 10)),
    },
    {
      'kind': 'confirm_setup',
      'pool_id': 'pool-7',
      'seat_id': 'seat-glow-7',
      'title': 'Set up Glow Studio (Pool 7)',
      'due_at': _utc(DateTime(2026, 12, 8, 17)),
      'amount_minor': 12240,
    },
    {
      'kind': 'dispute',
      'pool_id': 'pool-7',
      'dispute_id': 'dispute-bean-there',
      'title': 'Bean There',
      // Board M2 says "Wed 10 Dec": a Wednesday in 2025. Kept as drawn.
      'due_at': _utc(DateTime(2025, 12, 10, 17)),
      'amount_minor': 12240,
    },
  ],
  'member_quotes': [
    {
      'text': 'Payroll just happens now. Saved me a whole afternoon a month.',
      'business_type': 'Hair salon',
      'town': 'Leeds',
      'tone': 'good',
    },
    {
      'text': 'Pension setup was painless. Clear and honest pricing.',
      'business_type': 'Vet practice',
      'town': 'Harrogate',
      'tone': 'good',
    },
    {
      'text': 'Took two days to hear back at month end.',
      'business_type': 'Dental practice',
      'town': 'Leeds',
      'tone': 'mixed',
    },
  ],
};

String _utc(DateTime local) => local.toUtc().toIso8601String();
