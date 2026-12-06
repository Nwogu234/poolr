import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../data/admin_api.dart';

/// One scored area of an inspection (`inspections.area_scores`:
/// `{area: {weight, ai, inspector, evidence}}`).
class AreaScore {
  const AreaScore({
    required this.key,
    required this.area,
    required this.weight,
    required this.claude,
    required this.inspector,
    required this.evidence,
  });

  /// The `area_scores` key ('delivery'), sent back to `save_inspection`.
  final String key;

  /// Shown name ('Delivery on time').
  final String area;

  /// Most points this area can give. The weights add up to 100.
  final int weight;

  /// Claude's draft score (`ai`).
  final int claude;

  /// The inspector's score (`inspector`), starts as Claude's.
  final int inspector;

  /// Link text for the data behind the score ("41 setups").
  final String evidence;

  factory AreaScore.fromJson(String key, Map<String, Object?> j) {
    final ai = (j['ai'] as num?)?.toInt() ?? 0;
    return AreaScore(
      key: key,
      area: areaLabels[key] ?? _capitalised(key),
      weight: (j['weight'] as num?)?.toInt() ?? 0,
      claude: ai,
      inspector: (j['inspector'] as num?)?.toInt() ?? ai,
      evidence: j['evidence'] as String? ?? '',
    );
  }
}

/// Shown names of the six weighted areas (`inspection.weights`), in board
/// order. Unknown keys follow, in the order the server sent them.
const areaLabels = {
  'delivery': 'Delivery on time',
  'renewals': 'Renewals and value',
  'disputes': 'Disputes and fairness',
  'feedback': 'Member feedback',
  'responsiveness': 'Responsiveness',
  'listing': 'Clear listing',
};

String _capitalised(String s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1).replaceAll('_', ' ')}';

/// A run of the report text. Highlighted runs link to their evidence.
class ReportSpan {
  const ReportSpan(this.text, {this.evidence, this.warning = false});

  final String text;

  /// What the highlight points to; null for plain text.
  final String? evidence;

  /// Amber tint (a weakness) instead of the blue evidence tint.
  final bool warning;
}

/// Splits `report_md` into plain and highlighted runs. A highlight is a
/// markdown link to an area, `[text](evidence:delivery)`, or
/// `[text](weakness:responsiveness)` for an amber one; the highlight points
/// to that area's evidence line. Nothing else is interpreted: the rest is
/// shown as plain text, exactly as written.
List<ReportSpan> parseReport(String md, Map<String, String> evidenceByArea) {
  final link = RegExp(r'\[([^\]]+)\]\((evidence|weakness):([a-z_]+)\)');
  final spans = <ReportSpan>[];
  var at = 0;
  for (final m in link.allMatches(md)) {
    if (m.start > at) spans.add(ReportSpan(md.substring(at, m.start)));
    final evidence = evidenceByArea[m.group(3)];
    spans.add(
      evidence == null || evidence.isEmpty
          ? ReportSpan(m.group(1)!)
          : ReportSpan(m.group(1)!, evidence: evidence, warning: m.group(2) == 'weakness'),
    );
    at = m.end;
  }
  if (at < md.length) spans.add(ReportSpan(md.substring(at)));
  return spans;
}

/// "Before you sign" items, in the order of `sign_off_inspection`'s
/// `p_opened_evidence`, `p_both_sides_shown`, `p_no_link`. They always start
/// unticked: the inspector ticks each one every time.
const inspectionChecks = [
  'I opened the evidence for each score',
  'Strengths and weaknesses both shown',
  'I have no link to this vendor',
];

/// Claude's draft inspection waiting for sign-off (board A3), read from
/// `inspections` (with the vendor's name from `vendors` and its past
/// inspections for the trend).
class InspectionDraft {
  const InspectionDraft({
    required this.id,
    required this.vendorId,
    required this.vendorName,
    required this.quarter,
    required this.areas,
    required this.report,
    required this.summary,
    required this.strengths,
    required this.improvements,
    required this.replyDue,
    required this.trend,
  });

  final String id;
  final String vendorId;
  final String vendorName;

  /// e.g. 'Q4 2026' (stored as '2026-Q4').
  final String quarter;
  final List<AreaScore> areas;
  final List<ReportSpan> report;

  /// Sent back unchanged to `save_inspection`, which needs them.
  final String summary;
  final List<String> strengths;
  final List<String> improvements;

  /// `vendor_reply_due`; null until the inspection is signed off.
  final DateTime? replyDue;

  /// Past results, newest last ("Q3 · Good · 74").
  final List<String> trend;

  int get claudeTotal => areas.fold(0, (sum, a) => sum + a.claude);
  int get weightTotal => areas.fold(0, (sum, a) => sum + a.weight);
}

/// What `sign_off_inspection` returns.
class SignOffResult {
  const SignOffResult({required this.status, required this.vendorReplyDue});

  factory SignOffResult.fromJson(Map<String, Object?> j) =>
      SignOffResult(status: j['status'] as String, vendorReplyDue: DateTime.parse(j['vendor_reply_due'] as String));

  final String status;
  final DateTime vendorReplyDue;
}

/// Grade for a score out of 100.
StampGrade gradeForScore(int score) => switch (score) {
  >= 85 => StampGrade.outstanding,
  >= 60 => StampGrade.good,
  >= 40 => StampGrade.requiresImprovement,
  _ => StampGrade.inadequate,
};

/// The `grade` enum as stored (`requires_improvement`), or null.
StampGrade? gradeFromJson(Object? g) => switch (g) {
  'outstanding' => StampGrade.outstanding,
  'good' => StampGrade.good,
  'requires_improvement' => StampGrade.requiresImprovement,
  'inadequate' => StampGrade.inadequate,
  'vetted' => StampGrade.vetted,
  _ => null,
};

/// '2026-Q4' -> ('Q4', '2026').
(String, String) _splitQuarter(String q) {
  final parts = q.split('-');
  return parts.length == 2 ? (parts[1], parts[0]) : (q, '');
}

String quarterLabel(String q) {
  final (quarter, year) = _splitQuarter(q);
  return year.isEmpty ? quarter : '$quarter $year';
}

String _quarterOf(DateTime d) => 'Q${(d.month - 1) ~/ 3 + 1}';

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// 'Fri 18 Dec', as the board writes dates.
String shortDate(DateTime d) {
  final l = d.toLocal();
  return '${_weekdays[l.weekday - 1]} ${l.day} ${_months[l.month - 1]}';
}

/// Shown when an evidence link or highlight is tapped (no real links yet).
const evidenceLinkNote = 'Opens a short-lived secure link once connected';

/// Reads and writes inspections through the admin API.
class InspectionRepository {
  const InspectionRepository(this._api);

  final AdminApi _api;

  /// Table read: one row of `inspections`, by [id] or else the oldest one
  /// waiting for sign-off. Null when there is none.
  Future<Map<String, Object?>?> _draftRow(String? id) async {
    final rows = (await _api.rpc(
      'table:inspections',
      id != null ? {'id': id} : {'status': 'in_review', 'order': 'created_at.asc', 'limit': 1},
    )).asMapList;
    return rows.isEmpty ? null : rows.first;
  }

  Future<InspectionDraft?> load({String? id}) async {
    final row = await _draftRow(id);
    if (row == null) return null;
    final vendorId = row['vendor_id'] as String;
    final results = await Future.wait([
      _api.rpc('table:vendors', {'id': vendorId}),
      _api.rpc('table:inspections', {'vendor_id': vendorId, 'status': 'published', 'order': 'quarter.asc'}),
    ]);
    final vendors = results[0].asMapList;
    final past = results[1].asMapList;
    final vendor = vendors.isEmpty ? const <String, Object?>{} : vendors.first;
    return fromJson(row, vendor: vendor, past: past);
  }

  /// Maps the `inspections` row, its `vendors` row and the vendor's
  /// published inspections to the page's model.
  static InspectionDraft fromJson(
    Map<String, Object?> row, {
    required Map<String, Object?> vendor,
    required List<Map<String, Object?>> past,
  }) {
    final scores = (row['area_scores'] as Map? ?? const {}).cast<String, Object?>();
    final keys = [
      ...areaLabels.keys.where(scores.containsKey),
      ...scores.keys.where((k) => !areaLabels.containsKey(k)),
    ];
    final areas = [for (final k in keys) AreaScore.fromJson(k, scores[k].asMap)];
    final evidence = {for (final a in areas) a.key: a.evidence};
    final summary = row['summary'] as String? ?? '';
    final reportMd = row['report_md'] as String?;
    final due = row['vendor_reply_due'] as String?;

    final approvedAt = vendor['approved_at'] as String?;
    final draftGrade = gradeFromJson(row['grade']);
    final draftScore = (row['score'] as num?)?.toInt();
    final trend = [
      if (approvedAt != null) '${_quarterOf(DateTime.parse(approvedAt))} · ${StampGrade.vetted.label}',
      for (final p in past)
        if (p['id'] != row['id'])
          [
            _splitQuarter(p['quarter'] as String).$1,
            ?gradeFromJson(p['grade'])?.label,
            if (p['score'] != null) '${p['score']}',
          ].join(' · '),
      if (row['status'] != 'published')
        '${[_splitQuarter(row['quarter'] as String).$1, ?draftGrade?.label, ?draftScore?.toString()].join(' · ')} (draft)',
    ];

    return InspectionDraft(
      id: row['id'] as String,
      vendorId: row['vendor_id'] as String,
      vendorName: vendor['trading_name'] as String? ?? vendor['business_name'] as String? ?? '',
      quarter: quarterLabel(row['quarter'] as String),
      areas: areas,
      report: parseReport(reportMd ?? summary, evidence),
      summary: summary,
      strengths: [for (final s in row['strengths'] as List? ?? const []) s as String],
      improvements: [for (final s in row['improvements'] as List? ?? const []) s as String],
      replyDue: due == null ? null : DateTime.parse(due),
      trend: trend,
    );
  }

  /// `save_inspection` with the inspector's scores. Summary, strengths and
  /// improvements go back as they are; the report text is left unchanged.
  Future<void> save(InspectionDraft draft, Map<String, int> scores) async {
    await _api.rpc('save_inspection', {
      'p_inspection_id': draft.id,
      'p_area_scores': scores,
      'p_summary': draft.summary,
      'p_strengths': draft.strengths,
      'p_improvements': draft.improvements,
    });
  }

  /// `sign_off_inspection` with the three "Before you sign" checks.
  Future<SignOffResult> signOff(
    String inspectionId, {
    required bool openedEvidence,
    required bool bothSidesShown,
    required bool noLink,
  }) async {
    final r = await _api.rpc('sign_off_inspection', {
      'p_inspection_id': inspectionId,
      'p_opened_evidence': openedEvidence,
      'p_both_sides_shown': bothSidesShown,
      'p_no_link': noLink,
    });
    return SignOffResult.fromJson(r.asMap);
  }
}

final inspectionRepositoryProvider = Provider<InspectionRepository>(
  (ref) => InspectionRepository(ref.watch(adminApiProvider)),
);

/// The draft being checked: by id (`/inspections?id=...`), or else the
/// oldest one waiting for sign-off. Null when nothing is waiting. Read
/// afresh each time the page opens; a failed read waits for "Try again".
final inspectionProvider = FutureProvider.autoDispose.family<InspectionDraft?, String?>(
  (ref, id) => ref.watch(inspectionRepositoryProvider).load(id: id),
  retry: (_, _) => null,
);
