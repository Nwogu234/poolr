import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/admin_api.dart';
import '../../providers.dart';
import '../../router.dart';

/// Outcome of one vetting check (the pill in the Result column).
enum CheckResult {
  pass('Pass'),
  youCheck('You check'),
  missing('Missing');

  const CheckResult(this.label);

  final String label;

  /// From the pre-check's `result` ('pass', 'you_check', 'missing').
  static CheckResult fromJson(Object? v) => switch (v) {
    'pass' => pass,
    'missing' => missing,
    _ => youCheck,
  };
}

/// One piece of evidence behind a check. [path] is the storage path in the
/// `vetting` bucket (`{vendor_id}/…`); the screen never builds a URL from it.
/// Once wired, tapping it asks the backend for a short-lived signed link.
class Evidence {
  const Evidence(this.label, {this.path});

  factory Evidence.fromJson(Map<String, Object?> j) => Evidence(j['label'] as String, path: j['path'] as String?);

  final String label;
  final String? path;
}

/// One row of the checklist on board A2.
class VettingCheck {
  const VettingCheck({required this.check, required this.result, this.evidence = const [], this.note});

  /// A finding from Claude's pre-check (fixture-only shape, see
  /// `fixture:vetting_ai_precheck`).
  factory VettingCheck.fromJson(Map<String, Object?> j) => VettingCheck(
    check: j['check'] as String,
    result: CheckResult.fromJson(j['result']),
    evidence: [for (final e in (j['evidence'] ?? const []).asMapList) Evidence.fromJson(e)],
    note: j['note'] as String?,
  );

  /// The Companies House row, from `vetting_company_check`.
  factory VettingCheck.fromCompanyCheck(Map<String, Object?> j) {
    const label = 'Company active, Companies House';
    if (j['checked'] != true) {
      return const VettingCheck(check: label, result: CheckResult.youCheck, note: 'Not looked up yet');
    }
    if (j['found'] != true) {
      return const VettingCheck(check: label, result: CheckResult.missing, note: 'Not found at Companies House');
    }
    if (j['active'] != true) {
      return VettingCheck(check: label, result: CheckResult.missing, note: 'Status: ${j['status'] ?? 'unknown'}');
    }
    final year = DateTime.tryParse(j['incorporated_on'] as String? ?? '')?.year;
    final number = Evidence('No. ${j['company_number']}${year == null ? '' : ', since $year'}');
    if (j['name_matches'] != true) {
      return VettingCheck(
        check: label,
        result: CheckResult.youCheck,
        evidence: [number, Evidence('Registered as ${j['registered_name']}')],
      );
    }
    return VettingCheck(check: label, result: CheckResult.pass, evidence: [number]);
  }

  final String check;
  final CheckResult result;

  /// Evidence links, shown joined by " · ".
  final List<Evidence> evidence;

  /// Plain text shown when there is no evidence ("Not in the listing").
  final String? note;
}

/// The vendor's category in its country, with slots and demand
/// (`admin_categories`).
class VettingCategory {
  const VettingCategory({
    required this.name,
    required this.slotsUsed,
    required this.maxVendors,
    required this.searches,
    required this.pledgesWaiting,
    required this.waitlistAfter,
  });

  /// One `admin_categories` row. "Waitlist after this" is its `waitlist`
  /// (vendors applying or in vetting).
  factory VettingCategory.fromJson(Map<String, Object?> j) => VettingCategory(
    name: (j['name'] as String).toLowerCase(),
    slotsUsed: (j['slots_used'] as num).toInt(),
    maxVendors: (j['max_vendors'] as num?)?.toInt() ?? 0,
    searches: (j['searches_30d'] as num).toInt(),
    pledgesWaiting: (j['pledges_waiting'] as num).toInt(),
    waitlistAfter: (j['waitlist'] as num).toInt(),
  );

  final String name;
  final int slotsUsed;
  final int maxVendors;
  final int searches;
  final int pledgesWaiting;
  final int waitlistAfter;
}

/// What staff decide on an application.
///
/// Approve and Decline map to `vetting_decide(p_vendor_id, p_approve, p_note)`;
/// Ask for something first maps to `vetting_advance(p_vendor_id, p_to_stage,
/// p_note)` with the application's current stage, so it stays where it is
/// with the note as the request.
enum VettingDecision {
  approve('Approve and list'),
  ask('Ask for something first'),
  decline('Decline, with reasons');

  const VettingDecision(this.label);

  final String label;

  static VettingDecision fromJson(Object? v) => switch (v) {
    'approve' => approve,
    'decline' => decline,
    _ => ask,
  };
}

/// A vendor's application under review: `vendors` and
/// `vetting_applications` (table reads), `vetting_company_check`,
/// `admin_categories`, and Claude's pre-check (fixture only for now).
class VettingReview {
  const VettingReview({
    required this.vendorId,
    required this.businessName,
    required this.shortName,
    required this.countryCode,
    required this.stage,
    required this.checks,
    required this.claudeSummary,
    required this.category,
    required this.suggestedDecision,
    required this.suggestedNote,
  });

  final String vendorId;

  /// "Clearcall Ltd" (`business_name`).
  final String businessName;

  /// "Clearcall" (`trading_name`, else `business_name`), used in the title
  /// and the send button.
  final String shortName;

  /// Two-letter code as staff see it, e.g. 'UK' (the database says 'GB').
  final String countryCode;

  /// `vetting_applications.stage`: application, identity_company,
  /// product_review or terms_check. "Ask for something first" keeps it.
  final String stage;
  final List<VettingCheck> checks;

  /// Claude's pre-check summary. Untrusted text: shown as plain Text.
  final String claudeSummary;

  /// Null when the country filter leaves out the vendor's country.
  final VettingCategory? category;
  final VettingDecision suggestedDecision;
  final String suggestedNote;
}

/// Reads and decides vetting applications through the admin API.
class VettingRepository {
  VettingRepository(this._api);

  final AdminApi _api;

  Future<VettingReview> load(String? vendorId, {String? countryCode}) async {
    vendorId ??= await _oldestWaiting();
    // Future.wait (not a record's .wait) so the first AdminApiException
    // reaches the screen as is.
    final [vendors, applications, company, categories, precheck] = await Future.wait([
      _api.rpc('table:vendors', {'id': vendorId}),
      _api.rpc('table:vetting_applications', {'vendor_id': vendorId}),
      _api.rpc('vetting_company_check', {'p_vendor_id': vendorId}),
      _api.rpc('admin_categories', {'p_country_code': countryCode}),
      _api.rpc('fixture:vetting_ai_precheck', {'p_vendor_id': vendorId}),
    ]);
    final vendor = vendors.asMapList.single;
    final application = applications.asMapList.single;
    final ai = precheck.asMap;
    final country = vendor['country_code'] as String;
    final category = categories.asMapList
        .where((c) => c['id'] == vendor['category_id'] && c['country_code'] == country)
        .firstOrNull;
    final businessName = vendor['business_name'] as String;
    return VettingReview(
      vendorId: vendorId,
      businessName: businessName,
      shortName: vendor['trading_name'] as String? ?? businessName,
      countryCode: displayCountryCode(country),
      stage: application['stage'] as String,
      checks: [
        VettingCheck.fromCompanyCheck(company.asMap),
        for (final f in (ai['findings'] ?? const []).asMapList) VettingCheck.fromJson(f),
      ],
      claudeSummary: ai['summary'] as String? ?? '',
      category: category == null ? null : VettingCategory.fromJson(category),
      suggestedDecision: VettingDecision.fromJson(ai['suggested_decision']),
      suggestedNote: ai['suggested_note'] as String? ?? '',
    );
  }

  /// The vendor that has waited longest in vetting.
  Future<String> _oldestWaiting() async {
    final rows = (await _api.rpc('table:vendors', {
      'status': 'vetting',
      'order': 'created_at.asc',
      'limit': 1,
    })).asMapList;
    if (rows.isEmpty) throw const AdminApiException('NOT_FOUND', 'No vendors are waiting for vetting.');
    return rows.single['id']! as String;
  }

  /// Approve and list / Decline, with reasons. Returns the vendor status.
  Future<String> decide(String vendorId, {required bool approve, required String note}) async {
    final r = await _api.rpc('vetting_decide', {'p_vendor_id': vendorId, 'p_approve': approve, 'p_note': note});
    return r.asMap['status'] as String;
  }

  /// Ask for something first: keeps the application at [stage] with [note].
  Future<String> ask(String vendorId, {required String stage, required String note}) async {
    final r = await _api.rpc('vetting_advance', {'p_vendor_id': vendorId, 'p_to_stage': stage, 'p_note': note});
    return r.asMap['stage'] as String;
  }
}

final vettingRepositoryProvider = Provider<VettingRepository>((ref) => VettingRepository(ref.watch(adminApiProvider)));

/// The vendor under review: the one opened from the risk queue, or (null)
/// the vendor that has waited longest in vetting.
final vettingVendorIdProvider = Provider<String?>((ref) => ref.watch(routeIdProvider));

/// The application on screen.
final vettingReviewProvider = FutureProvider<VettingReview>((ref) {
  ref.watch(signedInIdProvider);
  return ref
      .watch(vettingRepositoryProvider)
      .load(ref.watch(vettingVendorIdProvider), countryCode: ref.watch(countryFilterProvider)?.dbCode);
}, retry: (_, _) => null);
