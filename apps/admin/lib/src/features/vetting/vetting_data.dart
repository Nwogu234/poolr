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
/// `vetting` bucket (`{vendor_id}/…`); the screen never builds a URL from it
/// and shows such evidence as its name only (no signed-link call exists for
/// the admin portal yet). [isTestLogin] marks the vendor's saved test login,
/// which staff reveal with `reveal_vendor_test_login`.
class Evidence {
  const Evidence(this.label, {this.path, this.isTestLogin = false});

  factory Evidence.fromJson(Map<String, Object?> j) =>
      Evidence(j['label'] as String, path: j['path'] as String?, isTestLogin: j['kind'] == 'test_login');

  final String label;
  final String? path;
  final bool isTestLogin;
}

/// One row of the checklist on board A2.
class VettingCheck {
  const VettingCheck({required this.check, required this.result, this.evidence = const [], this.note});

  /// A finding from Claude's pre-check (`vetting_review().ai_precheck.findings`;
  /// the finding fields are not in the contract yet:
  /// `{check, result, evidence[{label, path?, kind?}], note?}`).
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
/// Ask for something first maps to `request_vetting_info(p_vendor_id, p_kind,
/// p_title, p_body)` with the note as the body: the stage stays where it is
/// and the vendor sees the request on their Vetting status page.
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

/// A vendor's application under review: `vetting_review` (the vendor, the
/// application and Claude's pre-check), `vetting_company_check` and
/// `admin_categories`.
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
    this.testLoginSaved = false,
  });

  final String vendorId;

  /// "Clearcall Ltd" (`business_name`).
  final String businessName;

  /// "Clearcall" (`trading_name`, else `business_name`), used in the title
  /// and the send button.
  final String shortName;

  /// Two-letter code as staff see it, e.g. 'UK' (the database says 'GB').
  final String countryCode;

  /// `vetting_review().stage`: application, identity_company, product_review
  /// or terms_check (null when there is no application).
  final String? stage;
  final List<VettingCheck> checks;

  /// Claude's pre-check summary. Untrusted text: shown as plain Text.
  final String claudeSummary;

  /// Null when the country filter leaves out the vendor's country.
  final VettingCategory? category;
  final VettingDecision suggestedDecision;
  final String suggestedNote;

  /// The vendor saved a test login (yes/no only; the value is revealed on
  /// request and never kept).
  final bool testLoginSaved;
}

/// Where the bank name check (Confirmation of Payee) stands, from
/// `vendor_bank_check_status`. No account numbers here.
class BankCheckStatus {
  const BankCheckStatus({
    required this.status,
    required this.numberOnFile,
    this.bankName,
    this.last4,
    this.holderName,
    this.checkedAt,
  });

  factory BankCheckStatus.fromJson(Map<String, Object?> j) => BankCheckStatus(
    status: j['status'] as String? ?? 'no_bank',
    numberOnFile: j['number_on_file'] == true,
    bankName: j['bank_name'] as String?,
    last4: j['last4'] as String?,
    holderName: j['holder_name'] as String?,
    checkedAt: DateTime.tryParse(j['checked_at'] as String? ?? ''),
  );

  /// no_bank, needed, match, close_match, no_match or unavailable.
  final String status;

  /// The vendor's account number is stored for the check (it is deleted once
  /// a result is recorded).
  final bool numberOnFile;
  final String? bankName;
  final String? last4;

  /// Untrusted (typed by the vendor): plain Text only.
  final String? holderName;
  final DateTime? checkedAt;

  String get label => switch (status) {
    'needed' => 'Not checked yet',
    'match' => 'Match',
    'close_match' => 'Close match',
    'no_match' => 'No match',
    'unavailable' => "Couldn't check",
    _ => 'No bank account added yet',
  };

  bool get hasBank => status != 'no_bank';

  /// Staff can show the details and run the check.
  bool get canReveal => hasBank && status != 'match' && numberOnFile;
}

/// The open (unsaved) check for the vendor's current bank account, from
/// `bank_checks_needed` (finance and admin only). Lets staff see how often the
/// details were shown and save a result without showing them again.
class OpenBankCheck {
  const OpenBankCheck({required this.checkId, required this.revealCount, this.revealedBy});

  /// The row for [vendorId], or null when no check is open for it.
  static OpenBankCheck? fromRows(Object? rows, String vendorId) {
    if (rows is! List) return null;
    for (final r in rows) {
      if (r is Map && r['vendor_id'] == vendorId && r['open_check_id'] is String) {
        return OpenBankCheck(
          checkId: r['open_check_id'] as String,
          revealCount: (r['reveal_count'] as num?)?.toInt() ?? 0,
          revealedBy: r['revealed_by'] as String?,
        );
      }
    }
    return null;
  }

  final String checkId;
  final int revealCount;

  /// Staff display name of whoever last showed the details. Plain Text.
  final String? revealedBy;
}

/// Times the details of one bank account can be shown (rule
/// vendor.bank_check_reveals_per_account).
const bankCheckMaxViews = 3;

/// The vendor's bank details for one check, from
/// `reveal_vendor_bank_for_check`. Kept only in the bank check card's state
/// while it is on screen; never in a provider.
class RevealedBank {
  const RevealedBank({
    required this.checkId,
    required this.sortCode,
    required this.accountNumber,
    required this.payeeName,
    this.companyNumber,
    this.bankName,
  });

  factory RevealedBank.fromJson(Map<String, Object?> j) => RevealedBank(
    checkId: j['check_id'] as String,
    sortCode: j['sort_code'] as String,
    accountNumber: j['account_number'] as String,
    payeeName: j['payee_name'] as String,
    companyNumber: j['company_number'] as String?,
    bankName: j['bank_name'] as String?,
  );

  final String checkId;
  final String sortCode;
  final String accountNumber;

  /// Untrusted: plain Text only.
  final String payeeName;
  final String? companyNumber;
  final String? bankName;

  /// "123456" as "12-34-56".
  String get sortCodeShown => RegExp(r'^\d{6}$').hasMatch(sortCode)
      ? '${sortCode.substring(0, 2)}-${sortCode.substring(2, 4)}-${sortCode.substring(4)}'
      : sortCode;
}

/// What the bank said about the name (`p_result`).
enum BankCheckResult {
  match('match', 'Match'),
  closeMatch('close_match', 'Close match'),
  noMatch('no_match', 'No match'),
  unavailable('unavailable', "Couldn't check");

  const BankCheckResult(this.code, this.label);

  final String code;
  final String label;

  static BankCheckResult? fromJson(Object? v) => values.where((r) => r.code == v).firstOrNull;
}

/// The answer of `record_vendor_bank_check`.
class BankCheckRecorded {
  const BankCheckRecorded({required this.result, required this.payoutsAllowed});

  final BankCheckResult? result;
  final bool payoutsAllowed;
}

/// Reads and decides vetting applications through the admin API.
class VettingRepository {
  VettingRepository(this._api);

  final AdminApi _api;

  /// Title of the request the vendor sees for "Ask for something first"
  /// (`request_vetting_info`; the note is the body).
  static const askTitle = 'Please add this before we list you';

  Future<VettingReview> load(String? vendorId, {String? countryCode}) async {
    vendorId ??= await _oldestWaiting();
    // Future.wait (not a record's .wait) so the first AdminApiException
    // reaches the screen as is.
    final [reviewJson, company, categories] = await Future.wait([
      _api.rpc('vetting_review', {'p_vendor_id': vendorId}),
      _api.rpc('vetting_company_check', {'p_vendor_id': vendorId}),
      _api.rpc('admin_categories', {'p_country_code': countryCode}),
    ]);
    final review = reviewJson.asMap;
    final vendor = review['vendor'].asMap;
    // Null until Claude's pre-check has run.
    final ai = review['ai_precheck'] == null ? const <String, Object?>{} : review['ai_precheck'].asMap;
    final country = vendor['country_code'] as String;
    // vetting_review names the category; admin_categories has a row per
    // category and country.
    final categoryName = (vendor['category'] as String?)?.toLowerCase();
    final category = categories.asMapList
        .where((c) => (c['name'] as String).toLowerCase() == categoryName && c['country_code'] == country)
        .firstOrNull;
    final businessName = vendor['business_name'] as String;
    return VettingReview(
      vendorId: vendorId,
      businessName: businessName,
      shortName: vendor['trading_name'] as String? ?? businessName,
      countryCode: displayCountryCode(country),
      stage: review['stage'] as String?,
      checks: [
        VettingCheck.fromCompanyCheck(company.asMap),
        for (final f in (ai['findings'] ?? const []).asMapList) VettingCheck.fromJson(f),
      ],
      claudeSummary: ai['summary'] as String? ?? '',
      category: category == null ? null : VettingCategory.fromJson(category),
      suggestedDecision: VettingDecision.fromJson(ai['suggested_decision']),
      suggestedNote: ai['suggested_note'] as String? ?? '',
      testLoginSaved: review['test_login_saved'] == true,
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

  /// Ask for something first: a request the vendor sees on their Vetting
  /// status page; the stage stays. Returns the request id.
  Future<String> ask(String vendorId, {required String note}) async {
    final r = await _api.rpc('request_vetting_info', {
      'p_vendor_id': vendorId,
      'p_kind': 'other',
      'p_title': askTitle,
      'p_body': note,
    });
    return r.asMap['request_id'] as String;
  }

  /// The vendor's saved test login. Needs a recent sign-in: call inside
  /// `withReauth`. Never store the answer.
  Future<String> revealTestLogin(String vendorId) async {
    final r = await _api.rpc('reveal_vendor_test_login', {'p_vendor_id': vendorId});
    return r.asMap['value'] as String;
  }

  Future<BankCheckStatus> bankCheckStatus(String vendorId) async =>
      BankCheckStatus.fromJson((await _api.rpc('vendor_bank_check_status', {'p_vendor_id': vendorId})).asMap);

  /// The open check for this vendor, if any. Never fails the card: a missing
  /// answer just hides the extras.
  Future<OpenBankCheck?> openBankCheck(String vendorId) async {
    try {
      return OpenBankCheck.fromRows(await _api.rpc('bank_checks_needed', const {}), vendorId);
    } on AdminApiException {
      return null;
    }
  }

  /// Bank details for the check. Needs a recent sign-in: call inside
  /// `withReauth`. The vendor is told; at most 3 views per bank account.
  Future<RevealedBank> revealBankForCheck(String vendorId) async =>
      RevealedBank.fromJson((await _api.rpc('reveal_vendor_bank_for_check', {'p_vendor_id': vendorId})).asMap);

  /// Records what the bank said. A money action: call inside `withReauth`.
  Future<BankCheckRecorded> recordBankCheck(
    String checkId, {
    required BankCheckResult result,
    String? nameReturned,
    String? note,
  }) async {
    final r = (await _api.rpc('record_vendor_bank_check', {
      'p_check_id': checkId,
      'p_result': result.code,
      'p_name_returned': nameReturned,
      'p_note': note,
    })).asMap;
    return BankCheckRecorded(
      result: BankCheckResult.fromJson(r['result']),
      payoutsAllowed: r['payouts_allowed'] == true,
    );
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
