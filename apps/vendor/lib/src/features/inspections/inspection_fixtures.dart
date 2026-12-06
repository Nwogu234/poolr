import 'package:poolr_supabase/poolr_supabase.dart';

import '../../data/sample_backend.dart';

/// The sample inspection's id.
const sampleInspectionId = '5e1f0c2a-0000-4000-8000-0000000a2026';

/// The reply typed on board V6 (not saved until "Send reply").
const sampleInspectionReply =
    'Reply time: 6 of the slow replies were over the bank holiday weekend, when our auto-reply gave members '
    'the emergency line.';

/// Payflow's Q4 2026 draft, word for word from board V6, as an
/// `inspections` row (status `sent_to_vendor`).
Map<String, Object?> sampleInspectionRow() => {
  'id': sampleInspectionId,
  'vendor_id': sampleVendorId,
  'quarter': '2026-Q4',
  'status': 'sent_to_vendor',
  'metrics': {
    'setups': 41,
    'setups_on_time': 41,
    'setups_not_done': 0,
    'members_at_start': 30,
    'members_kept': 27,
    'renewal_pct': 90,
    'disputes': 2,
    'disputes_upheld': 0,
    'disputes_resolved_by_vendor': 2,
    'feedback_ratings': 28,
    'feedback_avg': 4.1,
    'questions_and_cases': 35,
    'median_first_reply_hours': 22.0,
    'unanswered_questions': 3,
  },
  'area_scores': {'delivery': 24, 'renewals': 17, 'disputes': 14, 'feedback': 11, 'responsiveness': 5, 'listing': 3},
  'score': 74,
  'grade': 'good',
  'summary':
      'Payflow delivers reliably and members renew. Replies to members are slow, and the listing leaves out '
      'support hours. Fixing those two would likely reach Outstanding.',
  'strengths': [
    'Every one of 41 setups was done on or before the promised date.',
    '9 in 10 members renewed, above the payroll average of 7 in 10.',
    'No upheld disputes this quarter.',
  ],
  'improvements': [
    'First replies take 22 hours. Members expect 4.',
    'Support hours and the payslip limit are missing from the listing.',
    '3 members said onboarding emails were confusing.',
  ],
  'vendor_reply_due': '2026-12-19T12:00:00Z',
  'vendor_reply': null,
  'vendor_reply_kind': null,
  'vendor_reply_public': false,
  'vendor_replied_at': null,
  'next_due': null,
  'created_at': '2026-12-04T10:00:00Z',
};

/// Payflow's last published report (Q3 2026), as `inspection_report` returns it.
Map<String, Object?> sampleInspectionReport() => {
  'vendor_id': sampleVendorId,
  'quarter': '2026-Q3',
  'published_at': '2026-10-02T09:00:00Z',
  'next_due': '2027-01-02',
  'score': 74,
  'grade': 'good',
  'summary': 'Payflow delivers reliably and members renew.',
  'strengths': ['Setups were on time.'],
  'improvements': ['Replies to members are slow.'],
  'report_md': null,
  'areas': {
    'delivery': {'weight': 25, 'score': 23, 'evidence': ''},
    'renewals': {'weight': 20, 'score': 16, 'evidence': ''},
    'disputes': {'weight': 15, 'score': 14, 'evidence': ''},
    'feedback': {'weight': 15, 'score': 11, 'evidence': ''},
    'responsiveness': {'weight': 15, 'score': 6, 'evidence': ''},
    'listing': {'weight': 10, 'score': 4, 'evidence': ''},
  },
  'vendor_reply': null,
  'past': [
    {'quarter': '2026-Q2', 'grade': 'vetted', 'score': null},
  ],
};

/// The `inspections` table, `inspection_report`, and the right to reply.
/// Replying and accepting change the row, as the backend does.
void registerInspectionFixtures(FakePoolrApi api) {
  final row = sampleInspectionRow();
  api.table('inspections', [row]);
  api.onRpc('inspection_report', (_) => sampleInspectionReport());
  api.onRpc('reply_inspection', (p) {
    row
      ..['vendor_reply'] = p['p_reply']
      ..['vendor_reply_kind'] = p['p_kind']
      ..['vendor_reply_public'] = p['p_show_public']
      ..['vendor_replied_at'] = '2026-12-05T19:00:00Z';
    return {'ok': true};
  });
  api.onRpc('accept_inspection', (_) {
    row
      ..['status'] = 'published'
      ..['published_at'] = '2026-12-05T19:00:00Z'
      ..['next_due'] = '2027-03-05';
    return {'status': 'published'};
  });
}
