import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_core/poolr_core.dart';

/// Where the member's standing comes from. Mock until the backend lands.
final standingRepositoryProvider = Provider<StandingRepository>((ref) => MockStandingRepository());

final myStandingProvider = FutureProvider.autoDispose<MemberStanding>(
  (ref) => ref.watch(standingRepositoryProvider).myStanding(),
);
