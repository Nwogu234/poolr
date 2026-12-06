import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_core/poolr_core.dart';

import '../../providers.dart';

final myPoolsProvider = StreamProvider.autoDispose<List<MyPool>>(
  (ref) => ref.watch(poolsRepositoryProvider).watchMyPools(),
);

final myPoolsSummaryProvider = FutureProvider.autoDispose<MyPoolsSummary>(
  (ref) => ref.watch(poolsRepositoryProvider).summary(),
);

/// One of my pools, kept in step with My Pools.
final myPoolProvider = FutureProvider.autoDispose.family<MyPool, String>((ref, poolId) async {
  final list = await ref.watch(myPoolsProvider.future);
  return list.firstWhere((p) => p.pool.id == poolId, orElse: () => throw StateError('No pool $poolId'));
});

final poolPaymentsProvider = FutureProvider.autoDispose.family<List<PoolPayment>, String>(
  (ref, seatId) => ref.watch(poolsRepositoryProvider).payments(seatId),
);

final poolCommentsProvider = StreamProvider.autoDispose.family<PoolComments, String>(
  (ref, poolId) => ref.watch(commentsRepositoryProvider).watch(poolId),
);

final defaultCardProvider = FutureProvider.autoDispose<PaymentCard?>(
  (ref) => ref.watch(walletRepositoryProvider).defaultCard(),
);

final invoiceEmailProvider = FutureProvider.autoDispose<String>(
  (ref) => ref.watch(walletRepositoryProvider).invoiceEmail(),
);

/// Who is leaving my pool and what happens to the price (board 9d).
final poolOutlookProvider = FutureProvider.autoDispose.family<PoolOutlook, String>(
  (ref, poolId) => ref.watch(poolsRepositoryProvider).outlook(poolId),
);

/// What leaving costs (board 9e).
final leaveQuoteProvider = FutureProvider.autoDispose.family<LeaveQuote, String>(
  (ref, seatId) => ref.watch(poolsRepositoryProvider).leaveQuote(seatId),
);

/// The pool and its leave quote together, for the leave screen.
final leavePoolProvider = FutureProvider.autoDispose.family<(MyPool, LeaveQuote), String>((ref, poolId) async {
  final p = await ref.watch(myPoolProvider(poolId).future);
  final q = await ref.watch(leaveQuoteProvider(p.seatId).future);
  return (p, q);
});
