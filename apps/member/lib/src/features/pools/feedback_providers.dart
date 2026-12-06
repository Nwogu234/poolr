import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_core/poolr_core.dart';

import '../../data/feedback/supabase_feedback_repository.dart';
import '../../providers.dart';
import 'pool_providers.dart';

final feedbackRepositoryProvider = Provider<FeedbackRepository>(
  (ref) => ref.watch(useBackendProvider)
      ? SupabaseFeedbackRepository(ref.watch(poolrApiProvider))
      : MockFeedbackRepository(),
);

/// The pool and the member's saved feedback for its seat (null if none).
final feedbackFormProvider = FutureProvider.autoDispose.family<(MyPool, VendorFeedback?), String>((ref, poolId) async {
  final p = await ref.watch(myPoolProvider(poolId).future);
  final saved = await ref.watch(feedbackRepositoryProvider).load(p.seatId);
  return (p, saved);
});
