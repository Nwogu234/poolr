import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import 'deals_mapper.dart';
import 'vendor_mapper.dart';

/// [VendorRepository] over `vendors` (approved vendors are readable signed
/// out), the vendor's live `products`, and the public
/// `inspection_report(p_vendor_id, p_quarter?)` RPC.
///
/// The report is read through the RPC: `inspections` itself is not readable
/// by members (no `inspections_public_v` view exists in the migrations).
class SupabaseVendorRepository implements VendorRepository {
  SupabaseVendorRepository(this._api, {this.projectUrl});

  final PoolrApi _api;

  /// Supabase project URL, for public logo URLs (`logos` bucket).
  final String? projectUrl;

  @override
  Future<Vendor> vendor(String vendorId) async {
    final row = (await _vendorRow(vendorId)).firstOrNull;
    if (row == null) throw StateError('NOT_FOUND');
    final products = await _products(vendorId);
    final report = gradeOf(row['grade']) == Grade.vetted ? null : await _report(vendorId);
    return vendorOf(row, products: products, report: report, projectUrl: projectUrl);
  }

  @override
  Future<InspectionReport?> latestReport(String vendorId) async {
    final json = await _report(vendorId);
    if (json == null) return null;
    final row = (await _vendorRow(vendorId)).firstOrNull;
    return inspectionReportOf(json, vendorId: vendorId, vendorName: str(row?['business_name']) ?? '');
  }

  @override
  Future<String?> featuredDealId(String vendorId) async => str((await _products(vendorId)).firstOrNull?['id']);

  Future<List<Map<String, Object?>>> _vendorRow(String vendorId) =>
      _api.select('vendors', columns: vendorColumns, eq: {'id': vendorId}, limit: 1);

  Future<List<Map<String, Object?>>> _products(String vendorId) => _api.select(
    'products',
    columns: vendorProductColumns,
    eq: {'vendor_id': vendorId, 'status': 'live'},
    orderBy: 'name',
  );

  /// The latest published report, or null (`NOT_FOUND` before the first).
  Future<Map<String, Object?>?> _report(String vendorId) async {
    try {
      final json = await _api.rpc<Object?>('inspection_report', params: {'p_vendor_id': vendorId});
      return json is Map ? json.cast<String, Object?>() : null;
    } on PoolrRpcException catch (e) {
      if (e.code == 'NOT_FOUND') return null;
      rethrow;
    }
  }
}
