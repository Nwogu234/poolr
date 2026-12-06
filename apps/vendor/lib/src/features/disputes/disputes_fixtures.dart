import 'package:poolr_supabase/poolr_supabase.dart';

/// Bean There Ltd's open case in the sample data.
const sampleDisputeId = '4d2e9a10-0000-4000-8000-0000000d5701';

/// The member who opened it (their evidence lives under this id).
const _beanThereUser = 'u_bean_there_owner';

/// Board V7 in contract shape: `vendor_disputes`, `vendor_dispute_record`,
/// the open case's `dispute_events`, and `respond_dispute`.
void registerDisputesFixtures(FakePoolrApi api) {
  api.onRpc(
    'vendor_disputes',
    (_) => [
      {
        'dispute_id': sampleDisputeId,
        'case_number': 2041,
        'kind': 'member_problem',
        'status': 'open',
        'category': 'charged_wrongly',
        'business_name': 'Bean There Ltd',
        'pool_id': 'p_york_cafes',
        'pool_label': 'York Cafés pool',
        'product_name': 'Payflow Payroll',
        'created_at': '2026-12-03T09:00:00Z',
        'vendor_reply_due': '2026-12-10T17:00:00Z',
        'decide_by': null,
        'outcome': null,
        'held_minor': 3800,
        'title': '"Charged for 6 payslips, our plan covers 5"',
        'wanted_fix': 'refund_this_month',
        'currency': 'GBP',
        'refundable_minor': 3800,
        'refund_asked_minor': 400,
      },
      _closed(
        '4d2e9a10-0000-4000-8000-0000000d5610',
        2033,
        'not_delivered',
        '2026-10-14T10:00:00Z',
        'Late setup, Leeds',
      ),
      _closed(
        '4d2e9a10-0000-4000-8000-0000000d5402',
        2019,
        'charged_wrongly',
        '2026-08-06T10:00:00Z',
        'Wrong VAT rate',
      ),
      _closed('4d2e9a10-0000-4000-8000-0000000d5301', 2007, 'poor_support', '2026-07-22T10:00:00Z', 'Login issue'),
    ],
  );
  api.onRpc(
    'vendor_dispute_record',
    (_) => {
      'strikes': 0,
      'upheld': 0,
      'pools': 9,
      'upheld_rate_pct': 0,
      'resolved_by_you': 3,
      'median_days_to_fix': 1.0,
      'penalty_until': null,
    },
  );
  api.table('dispute_events', [
    {
      'id': 9101,
      'dispute_id': sampleDisputeId,
      'actor_role': 'member',
      'author_id': _beanThereUser,
      'body': 'November invoice shows 6 payslips at £4 extra. The listing says up to 5 included. Asking for £4 back.',
      'evidence': ['$_beanThereUser/invoice-nov.pdf'],
      'created_at': '2026-12-03T09:00:00Z',
    },
    {
      'id': 9102,
      'dispute_id': sampleDisputeId,
      'actor_role': 'system',
      'author_id': null,
      'body': "Only Bean There's November payment (£38) is paused while this is open. Everything else pays as normal.",
      'evidence': <String>[],
      'created_at': '2026-12-03T09:01:00Z',
    },
  ]);
  api.onRpc('respond_dispute', (args) {
    final status = switch (args['p_action']) {
      'refund_and_close' => 'decided',
      'offer' => 'vendor_replied',
      _ => 'escalated',
    };
    return {'status': status};
  });
}

Map<String, Object?> _closed(String id, int caseNumber, String category, String createdAt, String title) => {
  'dispute_id': id,
  'case_number': caseNumber,
  'kind': 'member_problem',
  'status': 'decided',
  'category': category,
  'business_name': 'Bean There Ltd',
  'pool_id': 'p_york_cafes',
  'pool_label': 'York Cafés pool',
  'product_name': 'Payflow Payroll',
  'created_at': createdAt,
  'vendor_reply_due': null,
  'decide_by': null,
  'outcome': null,
  'held_minor': 0,
  'title': title,
  'wanted_fix': 'give_what_promised',
  'currency': 'GBP',
  'refundable_minor': 0,
};
