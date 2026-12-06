import 'package:poolr_supabase/poolr_supabase.dart';

/// `vendor_vetting_status`: Clearcall Ltd from board V1, a vendor in the
/// product review stage with one open ask from the reviewer.
void registerVettingFixtures(FakePoolrApi api) {
  api.onRpc('vendor_vetting_status', (_) => clearcallVettingJson());
}

/// Board V1's application as `vendor_vetting_status` returns it. Tests copy
/// and change it.
Map<String, Object?> clearcallVettingJson() => {
  'business_name': 'Clearcall',
  'status': 'vetting',
  'stage': 'product_review',
  'decided_at': null,
  'decision_note': null,
  'stages': [
    {
      'key': 'application',
      'label': 'Your application',
      'status': 'done',
      'done_at': '2026-11-28T11:00:00Z',
      'due_at': null,
    },
    {
      'key': 'identity_company',
      'label': 'ID and company check',
      'status': 'done',
      'done_at': '2026-11-29T15:30:00Z',
      'due_at': null,
    },
    {
      'key': 'product_review',
      'label': 'Product review',
      'status': 'in_progress',
      'done_at': null,
      'due_at': '2026-12-04T17:00:00Z',
    },
    {'key': 'terms_check', 'label': 'Terms check', 'status': 'next', 'done_at': null, 'due_at': null},
    {'key': 'approved', 'label': 'Approved', 'status': 'later', 'done_at': null, 'due_at': null},
  ],
  'requests': <Object?>[
    {
      'request_id': '5f0c2a1e-0000-4000-8000-00000000a001',
      'kind': 'test_login',
      'title': 'A test account for our reviewer',
      'body':
          "We'd like to try Clearcall as a real customer would: set up a number, make and receive calls. "
          'Please share a login for a test account.',
      'created_at': '2026-12-01T10:00:00Z',
    },
  ],
  'answers': {'company': 'Clearcall Ltd', 'country': 'GB', 'category': 'Business phones', 'bank_verified': true},
  'contact': {'name': 'Poolr Vendor Team', 'reply_hours': 24},
};
