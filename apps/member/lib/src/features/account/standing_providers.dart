import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_core/poolr_core.dart';

import '../../data/account/supabase_standing_repository.dart';
import '../../providers.dart';

/// Where the member's standing comes from. Mock until the backend lands.
final standingRepositoryProvider = Provider<StandingRepository>(
  (ref) => ref.watch(useBackendProvider)
      ? SupabaseStandingRepository(
          ref.watch(poolrApiProvider),
          userId: () => signedInUserId(ref),
          businessId: () => signedInBusinessId(ref),
        )
      : MockStandingRepository(),
);

final myStandingProvider = FutureProvider.autoDispose<MemberStanding>(
  (ref) => ref.watch(standingRepositoryProvider).myStanding(),
);
