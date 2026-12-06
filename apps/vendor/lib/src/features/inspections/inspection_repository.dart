import 'package:intl/intl.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import '../../routes.dart';
import 'inspection_data.dart';

/// Reads the vendor's own inspection (the `inspections` table under RLS,
/// plus the public `inspection_report` for weights and past reports) and
/// sends the right to reply (`reply_inspection`, `accept_inspection`).
class InspectionRepository {
  const InspectionRepository(this._api);

  final PoolrApi _api;

  /// Only what the page shows. Not `report_md` or the inspector's ids.
  static const columns = [
    'id',
    'quarter',
    'status',
    'metrics',
    'area_scores',
    'score',
    'grade',
    'summary',
    'strengths',
    'improvements',
    'vendor_reply_due',
    'vendor_reply',
    'vendor_reply_kind',
    'vendor_reply_public',
    'vendor_replied_at',
    'next_due',
    'created_at',
  ];

  /// The latest inspection the vendor can see, or null if there is none.
  Future<DraftInspection?> latest(String vendorId) async {
    final rows = await _api.select(
      'inspections',
      columns: columns,
      eq: {'vendor_id': vendorId},
      orderBy: 'created_at',
      descending: true,
      limit: 1,
    );
    if (rows.isEmpty) return null;
    Map<String, Object?>? report;
    try {
      final r = await _api.rpc<Object?>('inspection_report', params: {'p_vendor_id': vendorId});
      if (r is Map) report = r.cast<String, Object?>();
    } on PoolrRpcException catch (e) {
      // No published report yet (the first inspection).
      if (e.code != 'NOT_FOUND') rethrow;
    }
    return inspectionFromJson(rows.first, report: report);
  }

  Future<void> reply({
    required String inspectionId,
    required ReplyKind kind,
    required String reply,
    required bool showPublic,
  }) => _api.rpc<Object?>(
    'reply_inspection',
    params: {
      'p_inspection_id': inspectionId,
      'p_kind': kind.apiValue,
      'p_reply': reply,
      // TODO(contract): "Add evidence" isn't wired to uploads yet.
      'p_evidence_paths': const <String>[],
      'p_show_public': showPublic,
    },
  );

  Future<void> accept(String inspectionId) =>
      _api.rpc<Object?>('accept_inspection', params: {'p_inspection_id': inspectionId});
}

/// Area keys in `inspection.weights`, in board order, with their labels.
const _areaLabels = {
  'delivery': 'Delivery on time',
  'renewals': 'Renewals and value',
  'disputes': 'Disputes and fairness',
  'feedback': 'Member feedback',
  'responsiveness': 'Responsiveness',
  'listing': 'Clear listing',
};

/// TODO(contract): the weights are only readable through
/// `inspection_report().areas`, which needs a published report. These are
/// the `inspection.weights` rule defaults, used before the first one.
const _defaultWeights = {
  'delivery': 25,
  'renewals': 20,
  'disputes': 15,
  'feedback': 15,
  'responsiveness': 15,
  'listing': 10,
};

const _gradeLabels = {
  'vetted': 'Vetted',
  'outstanding': 'Outstanding',
  'good': 'Good',
  'requires_improvement': 'Requires improvement',
  'inadequate': 'Inadequate',
};

String gradeLabel(Object? grade) => _gradeLabels[grade] ?? '';

/// TODO(contract): the band edges are per-country rules (`grade.*_from`)
/// the vendor can't read; these are the defaults (40, 60, 85).
String gradeBands(Object? grade) => switch (grade) {
  'outstanding' => 'Outstanding is 85 and above.',
  'requires_improvement' => 'Requires improvement is 40 to 59. Good is 60 to 84.',
  'inadequate' => 'Inadequate is below 40. Requires improvement is 40 to 59.',
  _ => 'Good is 60 to 84. Outstanding is 85 and above.',
};

/// "2026-Q4" → "Q4 2026".
String quarterLabel(Object? quarter) {
  final m = RegExp(r'^(\d{4})-(Q[1-4])$').firstMatch('${quarter ?? ''}');
  return m == null ? '${quarter ?? ''}' : '${m[2]} ${m[1]}';
}

/// The `inspections` row (and the public report, if any) as the page's model.
DraftInspection inspectionFromJson(Map<String, Object?> row, {Map<String, Object?>? report}) {
  final metrics = _map(row['metrics']);
  final scores = _map(row['area_scores']);
  final reportAreas = _map(report?['areas']);
  final due = DateTime.tryParse('${row['vendor_reply_due'] ?? ''}')?.toLocal();

  final keys = [
    ..._areaLabels.keys.where(scores.containsKey),
    ...scores.keys.where((k) => !_areaLabels.containsKey(k)),
  ];
  final areas = [
    for (final k in keys)
      AreaScore(
        area: _areaLabels[k] ?? _humanise(k),
        score: _areaPoints(scores[k]),
        max: _weight(k, scores[k], reportAreas[k]),
        evidence: _evidence(k, metrics),
        evidenceRoute: k == 'listing' ? Routes.deal : Routes.inspections,
      ),
  ];

  final status = '${row['status'] ?? ''}';
  final replied = row['vendor_replied_at'] != null;
  final reply = InspectionReply(
    kind: ReplyKind.fromApi(row['vendor_reply_kind']) ?? ReplyKind.factWrong,
    text: (row['vendor_reply'] as String?) ?? '',
    showPublic: replied ? row['vendor_reply_public'] == true : true,
    status: status == 'published'
        ? ReplyStatus.accepted
        : replied
        ? ReplyStatus.replied
        : ReplyStatus.draft,
  );

  return DraftInspection(
    id: row['id']! as String,
    quarter: quarterLabel(row['quarter']),
    vendorReplyDue: due ?? DateTime(0),
    vendorReplyDueLabel: due == null ? '' : DateFormat('EEEE d MMMM').format(due),
    score: (row['score'] as num?)?.toInt() ?? 0,
    grade: gradeLabel(row['grade']),
    summary: (row['summary'] as String?) ?? '',
    gradeBands: gradeBands(row['grade']),
    areaScores: areas,
    strengths: _strings(row['strengths']),
    improvements: _strings(row['improvements']),
    howMade:
        'Claude drafted it from your delivery, renewal, dispute and feedback data. '
        '${inspectorLabel(row, report)} checked every claim against the evidence.',
    nextInspection: _nextInspection(row['next_due'], row['quarter']),
    pastReports: _past(report, row['quarter']),
    reply: reply,
  );
}

/// Who checked the report: "Inspector" and the name when the server sends one,
/// Who checked the report: "Inspector Sam Okafor"-style when the server sends a name,
/// otherwise "A Poolr inspector" (never a made-up name).
// TODO(contract): no inspector name is readable yet (only `inspector_id`,
// which isn't selected). An `inspector_name` in the row or in
// `inspection_report()` is used once Backend sends one.
String inspectorLabel(Map<String, Object?> row, Map<String, Object?>? report) {
  for (final v in [row['inspector_name'], report?['inspector_name']]) {
    if (v is String && v.trim().isNotEmpty) return 'Inspector ${v.trim()}';
  }
  return 'A Poolr inspector';
}

/// `area_scores` values are points (contract); the table may also hold
/// `{weight, ai, inspector, evidence}`, where the inspector's score counts.
int _areaPoints(Object? v) => switch (v) {
  num() => v.toInt(),
  Map() => ((v['inspector'] ?? v['ai']) as num?)?.toInt() ?? 0,
  _ => 0,
};

int _weight(String key, Object? score, Object? reportArea) {
  for (final w in [if (score is Map) score['weight'], if (reportArea is Map) reportArea['weight']]) {
    if (w is num && w > 0) return w.toInt();
  }
  return _defaultWeights[key] ?? 100;
}

String _evidence(String key, Map<String, Object?> m) {
  String count(Object? n, String one, String many) => n is num ? '${n.toInt()} ${n == 1 ? one : many}' : 'No data yet';
  return switch (key) {
    'delivery' => count(m['setups'], 'setup', 'setups'),
    'renewals' => m['renewal_pct'] is num ? '${(m['renewal_pct']! as num).round()}% renewed' : 'No data yet',
    'disputes' => m['disputes_upheld'] is num ? '${(m['disputes_upheld']! as num).toInt()} upheld' : 'No data yet',
    'feedback' => count(m['feedback_ratings'], 'private rating', 'private ratings'),
    'responsiveness' =>
      m['median_first_reply_hours'] is num
          ? '${_hours(m['median_first_reply_hours']! as num)} first reply'
          : 'No data yet',
    _ => 'Listing check',
  };
}

String _hours(num h) {
  final text = h == h.roundToDouble() ? '${h.toInt()}' : h.toStringAsFixed(1);
  return '$text ${h == 1 ? 'hr' : 'hrs'}';
}

/// `next_due` once published; for a draft, the last month of the next
/// quarter. TODO(contract): drafts have no `next_due`.
String _nextInspection(Object? nextDue, Object? quarter) {
  final d = DateTime.tryParse('${nextDue ?? ''}');
  if (d != null) return DateFormat('MMMM y').format(d);
  final m = RegExp(r'^(\d{4})-Q([1-4])$').firstMatch('${quarter ?? ''}');
  if (m == null) return '';
  var year = int.parse(m[1]!);
  var q = int.parse(m[2]!) + 1;
  if (q > 4) {
    q = 1;
    year++;
  }
  return DateFormat('MMMM y').format(DateTime(year, q * 3));
}

List<PastReport> _past(Map<String, Object?>? report, Object? currentQuarter) {
  if (report == null) return const [];
  final rows = [
    if (report['quarter'] != currentQuarter) report,
    for (final p in (report['past'] as List?) ?? const []) _map(p),
  ];
  return [
    for (final p in rows)
      PastReport(
        quarter: quarterLabel(p['quarter']),
        grade: gradeLabel(p['grade']),
        detail: p['grade'] == 'vetted' || p['score'] is! num ? 'listed on Poolr' : '${(p['score']! as num).toInt()}',
      ),
  ];
}

Map<String, Object?> _map(Object? v) => v is Map ? v.cast<String, Object?>() : const {};

List<String> _strings(Object? v) => [
  for (final s in (v as List?) ?? const [])
    if (s is String) s,
];

String _humanise(String key) {
  final t = key.replaceAll('_', ' ');
  return t.isEmpty ? t : t[0].toUpperCase() + t.substring(1);
}
