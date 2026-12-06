import '../models/pool_preview.dart';
import '../repositories/pool_preview_repository.dart';
import 'sample_data.dart';

class MockPoolPreviewRepository implements PoolPreviewRepository {
  @override
  Future<PoolPreview> preview(String shareSlug) async {
    final p = SampleData.payflowInvite;
    if (shareSlug != p.shareSlug) throw StateError('No pool for $shareSlug');
    return p;
  }
}
