import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_core/poolr_core.dart';

import '../../data/account/supabase_account_summary_repository.dart';
import '../../providers.dart';

final accountSummaryRepositoryProvider = Provider<AccountSummaryRepository>(
  (ref) => ref.watch(useBackendProvider)
      ? SupabaseAccountSummaryRepository(
          ref.watch(poolrApiProvider),
          userId: () => signedInUserId(ref),
          businessId: () => signedInBusinessId(ref),
        )
      : MockAccountSummaryRepository(),
);

/// The Account hub's row details plus the default card.
final accountSummaryProvider = FutureProvider.autoDispose<(AccountSummary, PaymentCard?)>((ref) async {
  final summary = ref.watch(accountSummaryRepositoryProvider).summary();
  final card = ref.watch(walletRepositoryProvider).defaultCard();
  return (await summary, await card);
});

/// Pro status (`businesses.pro_until`), for the "Try Poolr Pro" row.
final accountIsProProvider = StreamProvider.autoDispose<bool>((ref) => ref.watch(proRepositoryProvider).watchIsPro());
