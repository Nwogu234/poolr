import '../../data/fake_admin_api.dart';

/// The Clearcall sample application from board A2. The screen opens it
/// until picking a vendor from the risk queue lands.
const vettingSampleVendorId = 'sample-clearcall';

const _categoryId = 'sample-business-phones';

/// Contract-shaped sample answers for this page's RPCs (board sample data).
final vettingFixtures = <String, FakeHandler>{
  // Table read: `vendors` (data-model), filtered by id.
  'table:vendors': (p) => [
    {
      'id': vettingSampleVendorId,
      'business_name': 'Clearcall Ltd',
      'trading_name': 'Clearcall',
      'country_code': 'GB',
      'company_number': '13998201',
      'website': 'https://clearcall.example',
      'category_id': _categoryId,
      'status': 'vetting',
      'grade': null,
      'score': null,
      'approved_at': null,
    },
  ],
  // Table read: `vetting_applications` (data-model), filtered by vendor_id.
  'table:vetting_applications': (p) => [
    {
      'vendor_id': vettingSampleVendorId,
      'stage': 'product_review',
      'answers': <String, Object?>{},
      'documents': <String>[],
      'submitted_at': '2026-12-02T09:14:00Z',
      'decided_at': null,
      'decision_note': null,
    },
  ],
  'vetting_company_check': (p) => {
    'checked': true,
    'checked_at': '2026-12-02T09:15:00Z',
    'company_number': '13998201',
    'found': true,
    'active': true,
    'name_matches': true,
    'registered_name': 'CLEARCALL LTD',
    'status': 'active',
    'incorporated_on': '2022-03-14',
    'officers': [
      {'name': 'ADEYEMI, Tolu', 'role': 'director'},
    ],
  },
  'admin_categories': (p) => [
    {
      'id': _categoryId,
      'name': 'Business phones',
      'country_code': 'GB',
      'max_vendors': 3,
      'waitlist_open': true,
      'slots_used': 2,
      'waitlist': 2,
      'searches_30d': 61,
      'pledges_waiting': 9,
    },
    {
      'id': _categoryId,
      'name': 'Business phones',
      'country_code': 'US',
      'max_vendors': 3,
      'waitlist_open': true,
      'slots_used': 0,
      'waitlist': 0,
      'searches_30d': 4,
      'pledges_waiting': 0,
    },
  ],
  // FIXTURE ONLY (contract gap): `private.vetting_reviews.ai_precheck` is
  // "staff via admin RPCs only" and no admin RPC returns it yet. Shaped like
  // the `vetting-precheck` result `{findings[], risk, summary}`; the
  // finding fields and `suggested_decision` / `suggested_note` are not in
  // the contract.
  'fixture:vetting_ai_precheck': (p) => {
    'risk': 'low',
    'summary':
        'Small UK business phone provider, 3 years trading, 1,400 business customers. Pricing is clear. '
        'Outside reviews praise call quality; the most common complaint is slow number transfers (11 of 212). '
        'Support hours are missing from the listing. Suggest: ask for support hours, then approve.',
    'findings': [
      {
        'check': 'Director matches ID',
        'result': 'pass',
        'evidence': [
          {'label': 'Stripe ID and selfie'},
        ],
      },
      {
        'check': 'One identity, one bank',
        'result': 'pass',
        'evidence': [
          {'label': 'No other vendor shares these'},
        ],
      },
      {
        'check': 'Price is all-in, no extras',
        'result': 'pass',
        'evidence': [
          {'label': 'Listing check'},
        ],
      },
      {
        'check': 'Product works as described',
        'result': 'you_check',
        'evidence': [
          {'label': 'Test login', 'path': '$vettingSampleVendorId/test-login.pdf'},
          {'label': "Claude's notes"},
        ],
      },
      {
        'check': 'Reviews outside Poolr',
        'result': 'you_check',
        'evidence': [
          {'label': '4.6 on 212 reviews, 2 themes'},
        ],
      },
      {'check': 'Support hours stated', 'result': 'missing', 'note': 'Not in the listing'},
    ],
    'suggested_decision': 'ask',
    'suggested_note': "Please add your support hours to the listing. Then we'll list you.",
  },
  'vetting_decide': (p) => {'status': p['p_approve'] == true ? 'approved' : 'declined'},
  'vetting_advance': (p) => {'stage': p['p_to_stage']},
};
