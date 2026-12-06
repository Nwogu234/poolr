import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_core/poolr_core.dart';

/// Board "Next pool" data source. Mock until the Supabase implementation lands.
final nextPoolRepositoryProvider = Provider<NextPoolRepository>((ref) => MockNextPoolRepository());

final nextPoolProvider = FutureProvider.autoDispose.family<NextPoolOffer?, String>(
  (ref, dealId) => ref.watch(nextPoolRepositoryProvider).nextPool(dealId),
);
