import '../../data/fake_admin_api.dart';

/// `rules` rows the page shows (board A7 values; seeds in
/// supabase/migrations foundation and payouts). Global defaults only.
const _ruleValues = <String, num>{
  'fee.standard_bps': 1000,
  'fee.min_per_seat_minor': 200,
  'fee.lower_rate_threshold_minor': 50000,
  'fee.lower_rate_bps': 600,
  'standing.trusted_months': 6,
  'standing.long_standing_months': 12,
  'grade.outstanding_from': 85,
  'grade.good_from': 60,
  'grade.requires_improvement_from': 40,
  'grade.outstanding_fee_bps': 700,
  'grade.good_fee_bps': 1000,
  'grade.requires_improvement_fee_bps': 1000,
  'grade.outstanding_payout_days': 2,
  'strike.warnings': 2,
  'strike.penalty_fee_bps': 1200,
  'strike.reserve_bps': 1000,
  'strike.penalty_months': 6,
  'strike.suspend_at': 5,
  'strike.expire_clean_months': 12,
  'pool.default_start_at': 3,
  'pool.max_seats': 5,
  'payout.new_vendor_first_hold_days': 30,
  'payout.setup_hold_days': 7,
  'leave.notice_days': 30,
  'leave.leaver_months': 1,
  'leave.guarantee_months': 2,
  'leave.guarantee_cap_minor': 15000,
  'billing.retries': 3,
  'billing.retry_over_days': 7,
  'billing.poolr_reserve_bps': 500,
  'refund.second_approval_minor': 50000,
};

/// `rule_change_requests_pending()` rows for tests: a rules change by
/// another admin, one by the signed-in admin, a staff role grant and a kind
/// this portal doesn't know. The board has none pending, so the page's
/// default answer is empty. Names and emails are made up.
const samplePendingRuleChanges = <Map<String, Object?>>[
  {
    'request_id': 'rcr_notice',
    'kind': 'rules',
    'reason': 'Notice to leave a pool (days) 30 → 28',
    'created_at': '2026-12-05T09:00:00Z',
    'is_mine': false,
    'requested_by': 'Ada',
    'changes': [
      {
        'key': 'leave.notice_days',
        'country_code': null,
        'value': 28,
        'label': 'Notice to leave a pool (days)',
        'old_value': 30,
      },
    ],
  },
  {
    'request_id': 'rcr_retries',
    'kind': 'rules',
    'reason': 'Payment retries 3 → 4',
    'created_at': '2026-12-04T09:00:00Z',
    'is_mine': true,
    'requested_by': 'Sam Okafor',
    'changes': [
      {'key': 'billing.retries', 'country_code': null, 'value': 4, 'label': 'Payment retries', 'old_value': 3},
    ],
  },
  {
    'request_id': 'rcr_staff_finance',
    'kind': 'staff_role',
    'reason': 'Covers month-end payouts.',
    'created_at': '2026-12-03T09:00:00Z',
    'is_mine': false,
    'requested_by': 'Ada',
    'changes': {'role': 'finance', 'requested_display_name': 'Robin Vale'},
    'target': {
      'user_id': 'user_robin',
      'email': 'robin.vale@example.com',
      'current_role': 'inspector',
      'currently_active': true,
    },
  },
  {
    'request_id': 'rcr_future',
    'kind': 'payout_schedule',
    'reason': 'Something newer.',
    'created_at': '2026-12-02T09:00:00Z',
    'is_mine': false,
    'requested_by': 'Ada',
    'changes': <String, Object?>{},
  },
];

/// Contract-shaped sample answers for this page's RPCs (board sample data).
final rulesFixtures = <String, FakeHandler>{
  'table:rules': (p) => [
    for (final e in _ruleValues.entries) {'key': e.key, 'country_code': null, 'value': e.value, 'description': null},
  ],
  'table:countries': (p) => [
    {
      'code': 'GB',
      'name': 'United Kingdom',
      'currency': 'GBP',
      'tax_label': 'VAT 20%',
      'vat_rate_bps': 2000,
      'business_check': 'companies_house',
      'status': 'live',
    },
    {
      'code': 'US',
      'name': 'United States',
      'currency': 'USD',
      'tax_label': 'Sales tax, Stripe Tax',
      'vat_rate_bps': null,
      'business_check': 'ein_state_registry',
      'status': 'setting_up',
    },
  ],
  'rule_change_log': (p) => [
    {
      'at': '2026-12-03T10:00:00Z',
      'setting': 'payroll_slots', // not a rule on this page
      'old_value': 2,
      'new_value': 3,
      'requested_by': 'Ada',
      'approved_by': 'Sam',
      'summary': 'Payroll slots 2 → 3', // fixture-only
    },
    {
      'at': '2026-11-28T10:00:00Z',
      'setting': 'us_sales_tax', // not a rule on this page
      'old_value': false,
      'new_value': true,
      'requested_by': 'Sam',
      'approved_by': 'Ada',
      'summary': 'US sales tax turned on', // fixture-only
    },
  ].take((p['p_limit'] as int?) ?? 100).toList(),
  // The board's two changes are both decided: nothing waits.
  'rule_change_requests_pending': (p) => <Object?>[],
  'request_rule_change': (p) => {'request_id': 'rcr_new'},
  'decide_rule_change': (p) => {'status': p['p_approve'] == true ? 'approved' : 'rejected'},
};
