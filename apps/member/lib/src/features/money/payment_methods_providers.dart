import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_core/poolr_core.dart';

import '../../data/money/supabase_payment_methods_repository.dart';
import '../../providers.dart';

/// Saved cards. Mock until the Supabase implementation lands; tests override it.
final paymentMethodsRepositoryProvider = Provider<PaymentMethodsRepository>(
  (ref) => ref.watch(useBackendProvider)
      ? SupabasePaymentMethodsRepository(
          ref.watch(poolrApiProvider),
          businessId: () async => (await ref.read(currentUserProvider.future))?.businessId,
        )
      : MockPaymentMethodsRepository(),
);

final paymentMethodsProvider = StreamProvider.autoDispose<List<PaymentMethod>>(
  (ref) => ref.watch(paymentMethodsRepositoryProvider).watchPaymentMethods(),
);
