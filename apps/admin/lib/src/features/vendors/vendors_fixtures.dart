import '../../data/fake_admin_api.dart';

/// Contract-shaped sample answers for this page's RPCs (board A5 sample
/// data). Each read honours `p_country_code` (null = all countries).
final vendorsFixtures = <String, FakeHandler>{
  'admin_vendors': (p) {
    final country = p['p_country_code'] as String?;
    final status = p['p_status'] as String? ?? 'approved';
    return [
      for (final v in _vendors)
        if (v['status'] == status && (country == null || (v['countries'] as List).contains(country))) v,
    ];
  },
  'admin_categories': (p) {
    final country = p['p_country_code'] as String?;
    return [
      for (final c in _categories)
        if (country == null || c['country_code'] == country) c,
    ];
  },
  'unmet_demand': (p) {
    final country = p['p_country_code'] as String?;
    return {
      'searches': _searches,
      'connect_leads': _connect.length,
      // Fixture-only (contract gap): pledges waiting where no vendor is
      // listed, as the board's "Bookkeeping, US · 17 pledges".
      'fixture_pledge_gaps': [
        for (final g in _pledgeGaps)
          if (country == null || g['country_code'] == country) g,
      ],
    };
  },
  'connect_demand': (p) {
    final country = p['p_country_code'] as String?;
    // Board A5's leads are all UK connect pools.
    return country == null || country == 'GB' ? _connect : const <Map<String, Object?>>[];
  },
};

const _vendors = <Map<String, Object?>>[
  {
    'id': 'ven_payflow',
    'name': 'Payflow Ltd',
    'status': 'approved',
    'country_code': 'GB',
    'category': 'Payroll',
    'countries': ['GB'],
    'grade': 'good',
    'score': 74,
    'strikes': 0,
    'fee_bps': 1000,
    'approved_at': '2025-03-12T09:00:00Z',
  },
  {
    'id': 'ven_ledgerly',
    'name': 'Ledgerly',
    'status': 'approved',
    'country_code': 'GB',
    'category': 'Accounting',
    'countries': ['GB', 'US'],
    'grade': 'outstanding',
    'score': 91,
    'strikes': 0,
    'fee_bps': 700,
    'approved_at': '2025-01-20T09:00:00Z',
  },
  {
    'id': 'ven_clearbooks',
    'name': 'Clearbooks',
    'status': 'approved',
    'country_code': 'GB',
    'category': 'Accounting',
    'countries': ['GB'],
    'grade': 'good',
    'score': 66,
    'strikes': 1,
    'fee_bps': 1000,
    'approved_at': '2025-05-02T09:00:00Z',
  },
  {
    'id': 'ven_nimbus',
    'name': 'Nimbus HR',
    'status': 'approved',
    'country_code': 'GB',
    'category': 'HR software',
    'countries': ['GB'],
    'grade': 'requires_improvement',
    'score': 52,
    'strikes': 3,
    'fee_bps': 1200,
    'approved_at': '2025-06-18T09:00:00Z',
  },
  {
    'id': 'ven_brightline',
    'name': 'Brightline',
    'status': 'approved',
    'country_code': 'GB',
    'category': 'Business phones',
    'countries': ['GB'],
    'grade': 'vetted',
    'score': null,
    'strikes': 0,
    'fee_bps': 1000,
    'approved_at': '2026-11-24T09:00:00Z',
  },
];

const _categories = <Map<String, Object?>>[
  {
    'id': 'cat_payroll',
    'name': 'Payroll',
    'country_code': 'GB',
    'max_vendors': 3,
    'waitlist_open': true,
    'slots_used': 3,
    'waitlist': 4,
    'searches_30d': 212,
    'pledges_waiting': 0,
  },
  {
    'id': 'cat_accounting',
    'name': 'Accounting',
    'country_code': 'GB',
    'max_vendors': 4,
    'waitlist_open': true,
    'slots_used': 3,
    'waitlist': 1,
    'searches_30d': 184,
    'pledges_waiting': 0,
  },
  {
    'id': 'cat_phones',
    'name': 'Business phones',
    'country_code': 'GB',
    'max_vendors': 3,
    'waitlist_open': true,
    'slots_used': 2,
    'waitlist': 2,
    'searches_30d': 61,
    'pledges_waiting': 9,
  },
];

const _searches = <Map<String, Object?>>[
  {
    'query': 'Cyber insurance',
    'searches': 38,
    'people': 29,
    'last_at': '2026-12-05T16:40:00Z',
    // Fixture-only (contract gap): the board's "2 member pools".
    'fixture_member_pools': 2,
  },
  {'query': 'EV fleet charging', 'searches': 21, 'people': 17, 'last_at': '2026-12-04T11:05:00Z'},
];

const _pledgeGaps = <Map<String, Object?>>[
  {'category': 'Bookkeeping', 'country_code': 'US', 'pledges': 17},
];

const _connect = <Map<String, Object?>>[
  {
    'vendor_name': 'Tallyroll',
    'vendor_key': 'tallyroll',
    'pools': 3,
    'businesses': 11,
    'invite_asks': 8,
    'website': 'https://tallyroll.example',
  },
  {
    'vendor_name': 'Sumup Pro',
    'vendor_key': 'sumup pro',
    'pools': 2,
    'businesses': 7,
    'invite_asks': 5,
    'website': 'https://sumup.example',
  },
  {'vendor_name': 'Fleetio', 'vendor_key': 'fleetio', 'pools': 1, 'businesses': 4, 'invite_asks': 3, 'website': null},
];
