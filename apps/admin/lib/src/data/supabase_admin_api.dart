import 'package:poolr_core/poolr_core.dart' show ReauthRequiredException;
import 'package:poolr_supabase/poolr_supabase.dart';

import 'admin_api.dart';

/// [AdminApi] over the shared Supabase layer.
///
/// - `rpc(fn)` calls the Postgres function of that name (contract names).
/// - `rpc('table:<t>', filters)` is a read of table `t` under RLS: every key
///   is an equality filter except `order` (`col` or `col.asc` / `col.desc`)
///   and `limit`. Only the columns in [tableColumns] are read, because some
///   tables use column grants and the portal must not ask for more.
/// - `rpc('fixture:…')` names data the contract doesn't serve yet; a real
///   build answers with an empty map so the page shows nothing for it.
///
/// Errors arrive as [AdminApiException] with the contract code.
class SupabaseAdminApi implements AdminApi {
  SupabaseAdminApi(this._api);

  final PoolrApi _api;

  /// The columns each page reads, checked against the migrations.
  static const tableColumns = <String, List<String>>{
    'vendors': [
      'id',
      'business_name',
      'trading_name',
      'country_code',
      'company_number',
      'website',
      'category_id',
      'status',
      'grade',
      'score',
      'approved_at',
      'created_at',
    ],
    'vetting_applications': ['vendor_id', 'stage', 'decision_note'],
    'inspections': [
      'id',
      'vendor_id',
      'quarter',
      'status',
      'area_scores',
      'score',
      'grade',
      'summary',
      'strengths',
      'improvements',
      'report_md',
      'vendor_reply_due',
      'created_at',
    ],
    'disputes': [
      'id',
      'case_number',
      'kind',
      'vendor_id',
      'business_id',
      'category',
      'details',
      'wanted_fix',
      'status',
      'vendor_reply_due',
      'escalate_at',
      'decide_by',
      'created_at',
    ],
    'businesses': ['id', 'name', 'country_code'],
    'dispute_events': ['id', 'dispute_id', 'actor_role', 'body', 'evidence', 'created_at'],
    'approval_requests': [
      'id',
      'kind',
      'target_id',
      'vendor_id',
      'amount_minor',
      'currency',
      'reason',
      'requested_by',
      'status',
      'created_at',
    ],
    'rules': ['key', 'country_code', 'value', 'description'],
    'countries': ['code', 'name', 'currency', 'tax_label', 'vat_rate_bps', 'business_check', 'status'],
    'rule_change_requests': ['id', 'kind', 'requested_by', 'changes', 'reason', 'status', 'decided_by', 'created_at'],
  };

  @override
  Future<Object?> rpc(String fn, [Map<String, Object?> params = const {}]) async {
    try {
      if (fn.startsWith('fixture:')) return const <String, Object?>{};
      if (fn.startsWith('table:')) return await _select(fn.substring(6), params);
      return await _api.rpc<Object?>(fn, params: params);
    } on ReauthRequiredException {
      throw const AdminApiException('REAUTH_REQUIRED');
    } on PoolrRpcException catch (e) {
      throw AdminApiException(e.code, e.hint);
    }
  }

  Future<List<Map<String, Object?>>> _select(String table, Map<String, Object?> params) {
    final columns = tableColumns[table];
    if (columns == null) throw AdminApiException('NOT_FOUND', 'The portal does not read $table.');
    final eq = {...params}
      ..remove('order')
      ..remove('limit');
    final order = params['order'] as String?;
    final [orderBy, direction] = order == null ? [null, null] : [...order.split('.'), 'asc'].take(2).toList();
    return _api.select(
      table,
      columns: columns,
      eq: eq,
      orderBy: orderBy,
      descending: direction == 'desc',
      limit: (params['limit'] as num?)?.toInt(),
    );
  }
}
