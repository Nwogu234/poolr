import '../../data/fake_admin_api.dart';

/// Board A3's draft as an `inspections` row (data-model.md, with the
/// `summary`, `strengths` and `improvements` columns `save_inspection`
/// fills). `vendor_reply_due` is set only at sign-off.
final sampleInspectionRow = <String, Object?>{
  'id': 'insp_payflow_2026q4',
  'vendor_id': 'vnd_payflow',
  'quarter': '2026-Q4',
  'status': 'in_review',
  'area_scores': {
    'delivery': {'weight': 25, 'ai': 24, 'inspector': 24, 'evidence': '41 setups'},
    'renewals': {'weight': 20, 'ai': 17, 'inspector': 17, 'evidence': 'Renewal data'},
    'disputes': {'weight': 15, 'ai': 14, 'inspector': 14, 'evidence': '3 resolved, 0 upheld'},
    'feedback': {'weight': 15, 'ai': 11, 'inspector': 11, 'evidence': '28 private ratings'},
    'responsiveness': {'weight': 15, 'ai': 5, 'inspector': 5, 'evidence': 'Reply times'},
    'listing': {'weight': 10, 'ai': 3, 'inspector': 3, 'evidence': 'Listing check'},
  },
  'score': 74,
  'grade': 'good',
  'summary': 'Payflow delivers reliably and members renew. Replies are slow and the listing leaves out support hours.',
  'strengths': ['Every one of 41 setups was on time', '9 in 10 members renewed'],
  'improvements': ['First replies took 22 hours on average', 'The listing leaves out support hours'],
  'report_md':
      'Payflow delivers reliably and members renew. [Every one of 41 setups was on time](evidence:delivery), '
      'and [9 in 10 members renewed](evidence:renewals). Replies are slow: '
      '[first replies took 22 hours on average](weakness:responsiveness). The listing leaves out support hours.',
  'vendor_reply_due': null,
};

/// Payflow's earlier published inspection (the trend's "Q3 · Good · 74").
final samplePastInspections = <Map<String, Object?>>[
  {
    'id': 'insp_payflow_2026q3',
    'vendor_id': 'vnd_payflow',
    'quarter': '2026-Q3',
    'status': 'published',
    'score': 74,
    'grade': 'good',
    'published_at': '2026-10-02T09:00:00Z',
  },
];

/// Payflow in `vendors`: vetted and approved in Q2 (the trend's first line).
final sampleVendorRow = <String, Object?>{
  'id': 'vnd_payflow',
  'business_name': 'Payflow Ltd',
  'trading_name': null,
  'approved_at': '2026-05-14T09:00:00Z',
};

/// Contract-shaped sample answers for this page's RPCs (board sample data).
/// `table:` entries stand for plain table selects (RLS: staff read all).
final inspectionsFixtures = <String, FakeHandler>{
  'table:inspections': (p) {
    if (p['vendor_id'] != null) {
      return [
        for (final r in [...samplePastInspections, sampleInspectionRow])
          if (r['vendor_id'] == p['vendor_id'] && (p['status'] == null || r['status'] == p['status'])) r,
      ];
    }
    if (p['id'] != null && p['id'] != sampleInspectionRow['id']) return <Object?>[];
    return [sampleInspectionRow];
  },
  'table:vendors': (p) => [if (p['id'] == sampleVendorRow['id']) sampleVendorRow],
  'save_inspection': (p) {
    final score = (p['p_area_scores']! as Map).values.fold<int>(0, (sum, v) => sum + (v as int));
    final grade = switch (score) {
      >= 85 => 'outstanding',
      >= 60 => 'good',
      >= 40 => 'requires_improvement',
      _ => 'inadequate',
    };
    return {'score': score, 'grade': grade};
  },
  // Ten working days from Sunday 6 December 2026.
  'sign_off_inspection': (p) => {'status': 'sent_to_vendor', 'vendor_reply_due': '2026-12-18T10:00:00Z'},
};
