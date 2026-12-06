import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import 'pool_preview_mapper.dart';

/// [PoolPreviewRepository] over `pool_preview(p_share_slug)` (works signed
/// out; decision C1).
class SupabasePoolPreviewRepository implements PoolPreviewRepository {
  SupabasePoolPreviewRepository(this._api, {this.projectUrl});

  final PoolrApi _api;

  /// Supabase project URL, for public logo URLs (`logos` bucket).
  final String? projectUrl;

  @override
  Future<PoolPreview> preview(String shareSlug) async {
    try {
      final json = await _api.rpc<Object?>('pool_preview', params: {'p_share_slug': shareSlug});
      if (json is! Map) throw StateError('NOT_FOUND');
      return poolPreviewOf(json.cast<String, Object?>(), shareSlug: shareSlug, projectUrl: projectUrl);
    } on PoolrRpcException catch (e) {
      // The link doesn't exist, the pool closed, or the deal stopped.
      if (e.code == 'NOT_FOUND' || e.code == 'PRODUCT_NOT_LIVE') throw StateError(e.code);
      rethrow;
    }
  }
}
