import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_core/poolr_core.dart';

import '../../data/deals/supabase_next_pool_repository.dart';
import '../../providers.dart';

/// Board "Next pool" data source. Mock until the Supabase implementation lands.
final nextPoolRepositoryProvider = Provider<NextPoolRepository>(
  (ref) => ref.watch(useBackendProvider)
      ? SupabaseNextPoolRepository(
          ref.watch(poolrApiProvider),
          deals: ref.watch(dealsRepositoryProvider),
          businessId: () => ref.read(currentUserProvider).value?.businessId,
        )
      : MockNextPoolRepository(),
);

final nextPoolProvider = FutureProvider.autoDispose.family<NextPoolOffer?, String>(
  (ref, dealId) => ref.watch(nextPoolRepositoryProvider).nextPool(dealId),
);
