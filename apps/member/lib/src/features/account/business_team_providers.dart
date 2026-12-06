import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_core/poolr_core.dart';

/// Business details and the team. Mock until the Supabase implementation lands.
final teamRepositoryProvider = Provider<TeamRepository>((ref) => MockTeamRepository());

final businessTeamProvider = StreamProvider.autoDispose<BusinessTeam>(
  (ref) => ref.watch(teamRepositoryProvider).watch(),
);
