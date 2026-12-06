import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import 'evidence_storage.dart';
import 'problems_mapper.dart';

/// [ReportProblemRepository] on Supabase: `report_problem`, proof files in
/// the `evidence` bucket, and the reportable seats from `my_pools`.
class SupabaseReportProblemRepository implements ReportProblemRepository {
  SupabaseReportProblemRepository(
    this._api, {
    required this._businessId,
    DateTime Function()? now,
    EvidenceStorage? evidence,
  }) : _now = now ?? DateTime.now,
       _evidence = evidence ?? EvidenceStorage(_api);

  final PoolrApi _api;
  final String Function() _businessId;
  final DateTime Function() _now;
  final EvidenceStorage _evidence;

  /// CONTRACT GAP: no `reportable_pools` view. Falls back to `my_pools`
  /// (active and notice seats, and seats left in the last 90 days), with
  /// the reply window from the public `rules` table.
  @override
  Future<List<ReportablePool>> reportablePools() async {
    final businessId = _businessId();
    final rows = await _api.rpc<Object?>('my_pools', params: {'p_business_id': businessId});
    final days = await _vendorReplyWorkingDays(businessId);
    if (rows is! List) return const [];
    final now = _now();
    return [
      for (final r in rows.whereType<Map<Object?, Object?>>())
        ?reportablePoolFromMyPoolsJson(Map<String, Object?>.from(r), now: now, vendorReplyWorkingDays: days),
    ];
  }

  /// CONTRACT GAP: there is no endpoint for the matching pool-terms line,
  /// so the note is never shown.
  @override
  Future<String?> termsNote(String seatId, ProblemCategory category, String details) async => null;

  /// Refuses files over 10 MB and anything but images and PDFs before
  /// uploading (codes in [EvidenceRejected], as [ReportProblemException]).
  @override
  Future<String> uploadEvidence({required String userId, required EvidenceFile file}) async {
    try {
      return await _evidence.upload(userId: userId, fileName: file.name, bytes: file.bytes);
    } on EvidenceRejected catch (e) {
      throw ReportProblemException(e.code);
    } on PoolrRpcException catch (e) {
      throw ReportProblemException(e.code);
    }
  }

  @override
  Future<ReportProblemResult> report({
    required String seatId,
    required ProblemCategory category,
    required String details,
    required ProblemFix wantedFix,
    List<String> evidencePaths = const [],
  }) async {
    try {
      final json = await _api.rpc<Object?>(
        'report_problem',
        params: {
          'p_seat_id': seatId,
          'p_category': category.wire,
          'p_details': details,
          'p_wanted_fix': wantedFix.wire,
          'p_evidence_paths': evidencePaths,
        },
      );
      return reportProblemResultFromJson(Map<String, Object?>.from(json! as Map));
    } on PoolrRpcException catch (e) {
      // CONTRACT GAP: "not reportable" and "case already open" are both
      // WRONG_STATE.
      throw ReportProblemException(e.code);
    }
  }

  /// `rules.dispute.vendor_reply_working_days` for the business's country;
  /// 2 if it can't be read.
  Future<int> _vendorReplyWorkingDays(String businessId) async {
    try {
      final business = await _api.select(
        'businesses',
        columns: const ['id', 'country_code'],
        eq: {'id': businessId},
        limit: 1,
      );
      final rules = await _api.select(
        'rules',
        columns: const ['key', 'country_code', 'value'],
        eq: {'key': 'dispute.vendor_reply_working_days'},
      );
      final country = business.isEmpty ? null : business.first['country_code'] as String?;
      return vendorReplyWorkingDaysFromRules(rules, countryCode: country);
    } on PoolrRpcException {
      return 2;
    }
  }
}
