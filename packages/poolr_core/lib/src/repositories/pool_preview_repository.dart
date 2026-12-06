import '../models/pool_preview.dart';

/// Signed-out read of a shared pool link (`pool_preview` RPC).
abstract interface class PoolPreviewRepository {
  /// Throws [StateError] when the link doesn't exist or the pool closed.
  Future<PoolPreview> preview(String shareSlug);
}
