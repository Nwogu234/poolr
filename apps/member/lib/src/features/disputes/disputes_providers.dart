import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_core/poolr_core.dart';

import '../../data/problems/supabase_disputes_repository.dart';
import '../../providers.dart';

/// Problems and disputes. Mock until the Supabase implementation lands.
final disputesRepositoryProvider = Provider<DisputesRepository>(
  (ref) => ref.watch(useBackendProvider)
      ? SupabaseDisputesRepository(
          ref.watch(poolrApiProvider),
          businessId: () => signedInBusinessId(ref),
          userId: () => signedInUserId(ref),
        )
      : MockDisputesRepository(),
);

/// The business's cases with their member-visible timelines.
final disputesProvider = StreamProvider.autoDispose<List<Dispute>>(
  (ref) => ref.watch(disputesRepositoryProvider).watchDisputes(),
);

/// The pool "Report a problem" opens with: the first live seat (the report
/// screen lets the member change it). Null when there is none.
final reportProblemPoolIdProvider = StreamProvider.autoDispose<String?>(
  (ref) => ref.watch(poolsRepositoryProvider).watchMyPools().map((pools) {
    for (final p in pools) {
      if (!p.isFinished && (p.seatStatus == SeatStatus.active || p.seatStatus == SeatStatus.leaving)) {
        return p.pool.id;
      }
    }
    return null;
  }),
);
