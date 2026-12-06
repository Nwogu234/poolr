import 'package:poolr_core/poolr_core.dart';

import 'deals_mapper.dart';

/// Pure mapping for vendor profiles (`vendors`) and the public inspection
/// report (`inspection_report(p_vendor_id, p_quarter?)`).

/// `vendors` has a column grant (no `created_by`): list columns.
const vendorColumns = [
  'id',
  'business_name',
  'trading_name',
  'company_number',
  'logo_path',
  'about',
  'grade',
  'score',
  'approved_at',
];

/// The vendor's live products, for the tagline and "See the pool".
const vendorProductColumns = ['id', 'name', 'summary', 'status'];

/// Months between inspections (`inspection.every_months` rule).
const inspectionEveryMonths = 3;

/// Grade cut-offs for an area's share of its points (`grade.*_from` rules,
/// docs/decisions.md: Outstanding from 85, Good 60, Requires improvement 40).
Grade gradeForPercent(int pct) => pct >= 85
    ? Grade.outstanding
    : pct >= 60
    ? Grade.good
    : pct >= 40
    ? Grade.requiresImprovement
    : Grade.inadequate;

DateTime _addMonths(DateTime d, int months) => DateTime.utc(d.year, d.month + months, d.day);

/// A vendor profile from its `vendors` row, its live products and, once
/// inspected, its latest `inspection_report`.
Vendor vendorOf(
  Map<String, Object?> row, {
  List<Map<String, Object?>> products = const [],
  Map<String, Object?>? report,
  String? projectUrl,
}) {
  final id = str(row['id']) ?? '';
  final legal = str(row['business_name']) ?? '';
  final grade = gradeOf(row['grade']);
  final approvedAt = dateOf(row['approved_at']);
  final strengths = _lines(report?['strengths']);
  final improvements = _lines(report?['improvements']);
  final first = products.firstOrNull;
  return Vendor(
    id: id,
    name: str(row['trading_name']) ?? legal,
    legalName: legal,
    // CONTRACT GAP: vendors have no tagline; the first live product's summary stands in.
    tagline: str(first?['summary']) ?? str(first?['name']) ?? '',
    grade: grade,
    score: intOf(row['score']),
    brandColor: brandColorFor(id),
    logoUrl: vendorLogoUrl(projectUrl, row['logo_path']),
    // CONTRACT GAP: vendors have no town; null hides the "Registered in" line.
    town: null,
    companyNumber: str(row['company_number']),
    onPoolrSince: approvedAt,
    lastInspected: dateOf(report?['published_at']),
    // CONTRACT GAP: no first-inspection date; approval + inspection.every_months.
    firstInspectionDue: grade == Grade.vetted && approvedAt != null
        ? _addMonths(approvedAt, inspectionEveryMonths)
        : null,
    strengths: strengths,
    weaknesses: improvements,
    // CONTRACT GAP: no short "Does well / Needs work" lines; the report's
    // strengths and improvements are shown.
    doesWell: strengths,
    needsWork: improvements,
    about: str(row['about']),
    // CONTRACT GAP: no member reviews read (member_feedback is private);
    // 0 reviews and no featured quote.
    reviewCount: 0,
  );
}

List<String> _lines(Object? v) => v is List ? [for (final e in v) ?str(e)] : const [];

/// Display names for the inspection areas (`inspection.weights` keys).
// CONTRACT GAP: area keys come without labels; unknown keys are shown as
// the key with underscores turned into spaces.
const _areaNames = {
  'delivery': 'Delivery',
  'renewals': 'Keeping customers',
  'disputes': 'Disputes',
  'feedback': 'Member feedback',
  'responsiveness': 'Support',
  'listing': 'Honest listing',
};

String _areaName(String key) {
  final known = _areaNames[key];
  if (known != null) return known;
  final s = key.replaceAll('_', ' ');
  return s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

/// `{quarter: '2026-Q3', published_at, next_due, score, grade, summary,
/// areas{area: {weight, score, evidence}}, vendor_reply}` -> report. Areas
/// at Good or better go under "What they did right", the rest under
/// "Where they fell short", heaviest first.
InspectionReport inspectionReportOf(Map<String, Object?> json, {required String vendorId, required String vendorName}) {
  final q = RegExp(r'^(\d{4})-Q([1-4])$').firstMatch(str(json['quarter']) ?? '');
  final published = dateOf(json['published_at']) ?? DateTime.utc(1970);
  final areas = <(int, InspectionArea)>[];
  final raw = json['areas'];
  if (raw is Map) {
    for (final MapEntry(:key, :value) in raw.entries) {
      if (key is! String || value is! Map) continue;
      final weight = intOf(value['weight']) ?? 0;
      final points = intOf(value['score']) ?? 0;
      final pct = weight > 0 ? (points * 100 / weight).round() : 0;
      areas.add((
        weight,
        InspectionArea(name: _areaName(key), grade: gradeForPercent(pct), finding: str(value['evidence']) ?? ''),
      ));
    }
  }
  areas.sort((a, b) => b.$1.compareTo(a.$1));
  bool good(InspectionArea a) => a.grade == Grade.outstanding || a.grade == Grade.good;
  return InspectionReport(
    vendorId: vendorId,
    vendorName: vendorName,
    quarter: int.tryParse(q?.group(2) ?? '') ?? 1,
    year: int.tryParse(q?.group(1) ?? '') ?? published.year,
    // CONTRACT GAP: no inspection date in the report; the publish date stands in.
    inspectedOn: published,
    nextDue: dateOf(json['next_due']) ?? _addMonths(published, inspectionEveryMonths),
    grade: gradeOf(json['grade']),
    score: intOf(json['score']) ?? 0,
    summary: str(json['summary']) ?? '',
    didRight: [
      for (final (_, a) in areas)
        if (good(a)) a,
    ],
    fellShort: [
      for (final (_, a) in areas)
        if (!good(a)) a,
    ],
    vendorResponse: str(json['vendor_reply']),
  );
}
