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

/// `rule_change_requests` rows (the board's two, both decided).
final _requests = <Map<String, Object?>>[
  {
    'id': 'rcr_payroll_slots',
    'requested_by': 'staff_clemence',
    'changes': <String, Object?>{},
    'reason': 'Payroll slots 2 → 3',
    'status': 'approved',
    'decided_by': 'staff_sam',
    'created_at': '2026-12-02T15:00:00Z',
    'requested_by_name': 'Clemence', // fixture-only
  },
  {
    'id': 'rcr_us_sales_tax',
    'requested_by': 'staff_sam',
    'changes': <String, Object?>{},
    'reason': 'US sales tax turned on',
    'status': 'approved',
    'decided_by': 'staff_clemence',
    'created_at': '2026-11-27T15:00:00Z',
    'requested_by_name': 'Sam', // fixture-only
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
      'requested_by': 'Clemence',
      'approved_by': 'Sam',
      'summary': 'Payroll slots 2 → 3', // fixture-only
    },
    {
      'at': '2026-11-28T10:00:00Z',
      'setting': 'us_sales_tax', // not a rule on this page
      'old_value': false,
      'new_value': true,
      'requested_by': 'Sam',
      'approved_by': 'Clemence',
      'summary': 'US sales tax turned on', // fixture-only
    },
  ].take((p['p_limit'] as int?) ?? 100).toList(),
  'table:rule_change_requests': (p) => [
    for (final r in _requests)
      if (p['status'] == null || r['status'] == p['status']) r,
  ],
  'request_rule_change': (p) => {'request_id': 'rcr_new'},
  'decide_rule_change': (p) => {'status': p['p_approve'] == true ? 'approved' : 'rejected'},
};
