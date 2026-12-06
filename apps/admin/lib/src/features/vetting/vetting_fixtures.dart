import '../../data/fake_admin_api.dart';

/// The Clearcall sample application from board A2. The screen opens it
/// until picking a vendor from the risk queue lands.
const vettingSampleVendorId = 'sample-clearcall';

/// The Business phones category, served by the vendors page's
/// `admin_categories` fixture (one fake answers every page).
const _categoryId = 'cat_phones';

/// Contract-shaped sample answers for this page's RPCs (board sample data).
final vettingFixtures = <String, FakeHandler>{
  // Table read: `vendors` (data-model), for the vendor that has waited
  // longest in vetting.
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
  'vetting_review': (p) => {
    'vendor': {
      'vendor_id': vettingSampleVendorId,
      'business_name': 'Clearcall Ltd',
      'trading_name': 'Clearcall',
      'company_number': '13998201',
      'country_code': 'GB',
      'website': 'https://clearcall.example',
      'status': 'vetting',
      'category': 'Business phones',
    },
    'stage': 'product_review',
    'submitted_at': '2026-12-02T09:14:00Z',
    'updated_at': '2026-12-03T11:02:00Z',
    'decided_at': null,
    'answers': <String, Object?>{},
    'documents': <String>[],
    // Shaped like the `vetting-precheck` result `{findings[], risk, summary}`.
    // The finding fields and `suggested_decision` / `suggested_note` are not
    // in the contract yet.
    'ai_precheck': _aiPrecheck,
    'staff_notes': null,
    'requests': <Object?>[],
    'waiting_on_vendor': false,
    'test_login_saved': true,
    'bank': {'name_matches': true, 'id_verified': true},
  },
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
  'vetting_decide': (p) => {'status': p['p_approve'] == true ? 'approved' : 'declined'},
  'request_vetting_info': (p) => {'request_id': 'sample-request-1'},
  // Invented sample value; the real one lives in Supabase Vault.
  'reveal_vendor_test_login': (p) => {'value': 'reviewer@clearcall.example / Example-Pass-1'},
  'vendor_bank_check_status': (p) => {
    'status': 'needed',
    'checked_at': null,
    'number_on_file': true,
    'bank_name': 'Example Bank',
    'last4': '5678',
    'holder_name': 'Clearcall Ltd',
    'payouts_paused_until': null,
  },
  'bank_checks_needed': (p) => [
    {
      'vendor_id': vettingSampleVendorId,
      'business_name': 'Clearcall Ltd',
      'open_check_id': null,
      'reveal_count': 0,
      'revealed_by': null,
    },
  ],
  // Invented sample numbers.
  'reveal_vendor_bank_for_check': (p) => {
    'check_id': 'sample-bank-check-1',
    'sort_code': '112233',
    'account_number': '12345678',
    'payee_name': 'Clearcall Ltd',
    'company_number': '13998201',
    'bank_name': 'Example Bank',
    'last4': '5678',
  },
  'record_vendor_bank_check': (p) => {'ok': true, 'result': p['p_result'], 'payouts_allowed': p['p_result'] == 'match'},
};

/// Claude's pre-check for Clearcall, as `vetting_review().ai_precheck`.
const _aiPrecheck = <String, Object?>{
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
        {'label': 'Test login', 'kind': 'test_login'},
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
};
