import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_ui/poolr_ui.dart';

/// One scored area of an inspection (`inspections.area_scores`:
/// `{area: {ai, inspector}}`).
class AreaScore {
  const AreaScore({
    required this.area,
    required this.weight,
    required this.claude,
    required this.inspector,
    required this.evidence,
  });

  final String area;

  /// Most points this area can give. The weights add up to 100.
  final int weight;

  /// Claude's draft score (`ai`).
  final int claude;

  /// The inspector's score (`inspector`), starts as Claude's.
  final int inspector;

  /// Link text for the data behind the score ("41 setups").
  final String evidence;
}

/// A run of the report text. Highlighted runs link to their evidence.
class ReportSpan {
  const ReportSpan(this.text, {this.evidence, this.warning = false});

  final String text;

  /// What the highlight points to; null for plain text.
  final String? evidence;

  /// Amber tint (a weakness) instead of the blue evidence tint.
  final bool warning;
}

/// Claude's draft inspection waiting for sign-off (board A3). Saved with
/// `save_inspection(p_inspection_id, p_area_scores, p_report_md)` and signed
/// off with `sign_off_inspection(p_inspection_id)`.
class InspectionDraft {
  const InspectionDraft({
    required this.id,
    required this.vendorName,
    required this.quarter,
    required this.areas,
    required this.report,
    required this.checks,
    required this.replyWindowEnds,
    required this.trend,
  });

  final String id;
  final String vendorName;

  /// e.g. 'Q4 2026'.
  final String quarter;
  final List<AreaScore> areas;
  final List<ReportSpan> report;

  /// "Before you sign" items and whether each starts ticked.
  final List<(String, bool)> checks;

  /// Shown as on the board, e.g. 'Fri 19 Dec' (`vendor_reply_due`).
  final String replyWindowEnds;

  /// Past results, newest last ("Q3 · Good · 74").
  final List<String> trend;

  int get claudeTotal => areas.fold(0, (sum, a) => sum + a.claude);
  int get weightTotal => areas.fold(0, (sum, a) => sum + a.weight);
}

/// Grade for a score out of 100.
StampGrade gradeForScore(int score) => switch (score) {
  >= 85 => StampGrade.outstanding,
  >= 60 => StampGrade.good,
  >= 40 => StampGrade.requiresImprovement,
  _ => StampGrade.inadequate,
};

/// Shown when an evidence link or highlight is tapped (no real links yet).
const evidenceLinkNote = 'Opens a short-lived secure link once connected';

/// Sample data from board A3 until the admin views are wired.
const sampleInspection = InspectionDraft(
  id: 'insp_payflow_q4_2026',
  vendorName: 'Payflow Ltd',
  quarter: 'Q4 2026',
  areas: [
    AreaScore(area: 'Delivery on time', weight: 25, claude: 24, inspector: 24, evidence: '41 setups'),
    AreaScore(area: 'Renewals and value', weight: 20, claude: 17, inspector: 17, evidence: 'Renewal data'),
    AreaScore(area: 'Disputes and fairness', weight: 15, claude: 14, inspector: 14, evidence: '3 resolved, 0 upheld'),
    AreaScore(area: 'Member feedback', weight: 15, claude: 11, inspector: 11, evidence: '28 private ratings'),
    AreaScore(area: 'Responsiveness', weight: 15, claude: 5, inspector: 5, evidence: 'Reply times'),
    AreaScore(area: 'Clear listing', weight: 10, claude: 3, inspector: 3, evidence: 'Listing check'),
  ],
  report: [
    ReportSpan('Payflow delivers reliably and members renew. '),
    ReportSpan('Every one of 41 setups was on time', evidence: '41 setups'),
    ReportSpan(', and '),
    ReportSpan('9 in 10 members renewed', evidence: 'Renewal data'),
    ReportSpan('. Replies are slow: '),
    ReportSpan('first replies took 22 hours on average', evidence: 'Reply times', warning: true),
    ReportSpan('. The listing leaves out support hours.'),
  ],
  checks: [
    ('I opened the evidence for each score', true),
    ('Strengths and weaknesses both shown', true),
    ('I have no link to this vendor', false),
  ],
  replyWindowEnds: 'Fri 19 Dec',
  trend: ['Q2 · Vetted', 'Q3 · Good · 74', 'Q4 · Good · 74 (draft)'],
);

/// The draft being checked. Replaced by the `inspections` read when wiring lands.
final inspectionProvider = Provider<InspectionDraft>((ref) => sampleInspection);
