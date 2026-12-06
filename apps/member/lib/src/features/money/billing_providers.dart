import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_core/poolr_core.dart';

import '../../providers.dart';

/// Payment history, VAT invoices and invoice details. Mock until the
/// Supabase implementation lands; tests override this.
final billingRepositoryProvider = Provider<BillingRepository>((ref) => MockBillingRepository());

/// The signed-in business's id (Payments and invoices needs one).
final billingBusinessIdProvider = FutureProvider.autoDispose<String>((ref) async {
  final user = await ref.watch(currentUserProvider.future);
  final id = user?.businessId;
  if (id == null) throw StateError('No business');
  return id;
});

final billingOverviewProvider = FutureProvider.autoDispose<BillingOverview>((ref) async {
  final businessId = await ref.watch(billingBusinessIdProvider.future);
  return ref.watch(billingRepositoryProvider).overview(businessId);
});
