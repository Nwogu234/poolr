import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_core/poolr_core.dart';

import '../../data/account/supabase_team_repository.dart';
import '../../providers.dart';

/// Business details and the team. Mock until the Supabase implementation lands.
final teamRepositoryProvider = Provider<TeamRepository>(
  (ref) => ref.watch(useBackendProvider)
      ? SupabaseTeamRepository(
          ref.watch(poolrApiProvider),
          userId: () => signedInUserId(ref),
          businessId: () => signedInBusinessId(ref),
        )
      : MockTeamRepository(),
);

final businessTeamProvider = StreamProvider.autoDispose<BusinessTeam>(
  (ref) => ref.watch(teamRepositoryProvider).watch(),
);
