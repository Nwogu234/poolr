import 'package:intl/intl.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import '../../providers.dart' show countryName;
import '../payouts/bank_check.dart';
import 'vetting_data.dart';

/// Reads the vendor's vetting application from `vendor_vetting_status`.
class VettingRepository {
  const VettingRepository(this._api);

  final PoolrApi _api;

  /// [bankCheck] is Poolr's bank check (null for support or when it
  /// couldn't be read): the "Bank account" answer follows it.
  Future<VettingApplication> load(String vendorId, {BankCheckStatus? bankCheck}) async {
    final json = await _api.rpc<Object?>('vendor_vetting_status', params: {'p_vendor_id': vendorId});
    return vettingFromJson(_map(json), bankCheck: bankCheck);
  }
}

/// Maps `vendor_vetting_status` JSON onto the page's view model. The
/// "Bank account" answer follows [bankCheck] (`vendor_bank_check_status`),
/// not `answers.bank_verified`: "Verified" only for a match, the contract's
/// wording otherwise, and no row with no bank or no status (support).
VettingApplication vettingFromJson(Map<String, dynamic> j, {BankCheckStatus? bankCheck}) {
  final status = (j['status'] as String?) ?? '';
  final declined = status == 'declined';
  final stages = _list(j['stages']);
  final answers = _map(j['answers']);
  final contact = _map(j['contact']);
  final company = answers['company'] as String?;
  final country = answers['country'] as String?;
  final category = answers['category'] as String?;
  final note = (j['decision_note'] as String?)?.trim();
  return VettingApplication(
    tradingName: (j['business_name'] as String?) ?? '',
    status: status,
    stages: [for (var i = 0; i < stages.length; i++) _stage(i, _map(stages[i]), declined: declined)],
    requests: [
      for (final r in _list(j['requests']).map(_map))
        VettingRequest(
          id: (r['request_id'] as String?) ?? '',
          kind: (r['kind'] as String?) ?? 'other',
          title: (r['title'] as String?) ?? '',
          body: r['body'] as String?,
        ),
    ],
    // The backend only sends a note for declined applications; ignore one
    // that slips through otherwise.
    decisionNote: declined && note != null && note.isNotEmpty ? note : null,
    reviewChecks: vettingReviewChecks,
    answers: [
      if (company != null && company.isNotEmpty) VettingAnswer(label: 'Company', value: company),
      if (country != null && country.isNotEmpty) VettingAnswer(label: 'Selling in', value: countryName(country)),
      if (category != null && category.isNotEmpty) VettingAnswer(label: 'Category', value: category),
      if (_bankAnswer(bankCheck) case final bank?) VettingAnswer(label: 'Bank account', value: bank),
    ],
    contactName: (contact['name'] as String?) ?? 'Poolr vetting team',
    replyHours: (contact['reply_hours'] as num?)?.toInt(),
  );
}

String? _bankAnswer(BankCheckStatus? status) => switch (status) {
  null => null,
  BankCheckStatus.match => 'Verified',
  _ => bankCheckWording(status),
};

/// Board V1's stage names, by `vetting_stage` key. The backend's `label`
/// is used for any key the board doesn't name.
const _stageTitles = {
  'application': 'Application',
  'identity_company': 'Identity and company',
  'product_review': 'Product review',
  'terms_check': 'Terms check',
  'approved': 'Approved, Vetted badge',
};

VettingStage _stage(int index, Map<String, dynamic> s, {required bool declined}) {
  final key = (s['key'] as String?) ?? '';
  final name = _stageTitles[key] ?? (s['label'] as String?) ?? key;
  final doneAt = _date(s['done_at']);
  final dueAt = _date(s['due_at']);
  final (state, note) = switch (s['status']) {
    'done' => (VettingStageState.done, doneAt == null ? 'Done' : 'Done ${_day(doneAt)}'),
    'in_progress' when declined => (VettingStageState.current, 'Not approved'),
    'in_progress' => (VettingStageState.current, dueAt == null ? 'In progress' : 'In progress · due ${_day(dueAt)}'),
    _ when declined => (VettingStageState.upcoming, ''),
    _ when key == 'approved' => (VettingStageState.upcoming, 'Then your first pool'),
    'next' => (VettingStageState.upcoming, 'Next'),
    _ => (VettingStageState.upcoming, 'Later'),
  };
  return VettingStage(title: '${index + 1}. $name', note: note, state: state);
}

String _day(DateTime d) => DateFormat('d MMM').format(d);

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;

Map<String, dynamic> _map(Object? v) => v is Map ? v.cast<String, dynamic>() : const {};

List<Object?> _list(Object? v) => v is List ? v : const [];
