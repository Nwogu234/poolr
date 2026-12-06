import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/grade.dart';
import '../../l10n.dart';
import '../../providers.dart';
import '../../routes.dart';
import '../../widgets/flow_scaffold.dart';
import 'onboarding_controller.dart';

final _matchesProvider = FutureProvider.autoDispose<List<DealListing>>((ref) async {
  final picked = ref.watch(onboardingProvider).interests;
  final cats = await ref.watch(accountRepositoryProvider).categories();
  final names = cats.where((c) => picked.contains(c.id)).map((c) => c.name).toSet();
  return ref.watch(dealsRepositoryProvider).forInterests(names);
});

/// O7. You're in (step 5 of 5): matching pools, and a nudge to start one.
class DoneScreen extends ConsumerWidget {
  const DoneScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final s = ref.watch(onboardingProvider);
    final user = ref.watch(currentUserProvider).value;
    final matches = ref.watch(_matchesProvider).value ?? const <DealListing>[];
    final money = ref.watch(moneyFormatProvider);
    final first = (user?.firstName.isNotEmpty ?? false) ? user!.firstName : s.fullName.split(' ').first;
    final business = (user?.businessName ?? s.company?.name ?? '').replaceAll(RegExp(r'\s+Ltd$'), '');

    return FlowScaffold(
      step: 5,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FlowHeading(title: l10n.doneTitle(first), subtitle: l10n.doneSub(business)),
          const SizedBox(height: 18),
          for (final m in matches) ...[
            _MatchRow(
              listing: m,
              price: money.format(m.deal.startPrice),
              // Opens the deal page, which arrives in the next update.
              onTap: null,
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 4),
          Material(
            color: PoolrColors.lightBlue,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              // Start a pool arrives with My Pools.
              onTap: null,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Text('+', style: PoolrType.strong.copyWith(fontSize: 22)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: l10n.alreadyPayTitle,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            TextSpan(text: '\n${l10n.alreadyPaySub}'),
                          ],
                        ),
                        style: PoolrType.bodySm.copyWith(height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      bottom: PoolrButton(label: l10n.goToDeals, onPressed: () => context.go(Routes.deals)),
    );
  }
}

class _MatchRow extends StatelessWidget {
  const _MatchRow({required this.listing, required this.price, required this.onTap});

  final DealListing listing;
  final String price;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final d = listing.deal;
    final toStart = listing.openPool.toStart;
    final status = toStart == 0 || listing.openPool.joined == 0 ? l10n.poolOpen : l10n.moreToStart(toStart);
    return Material(
      color: PoolrColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: PoolrColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: PoolrColors.lightBlue, borderRadius: BorderRadius.circular(12)),
                child: Text(
                  d.vendor.name.characters.first,
                  style: PoolrType.strong.copyWith(fontWeight: FontWeight.w800, color: PoolrColors.blue),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(d.vendor.name, style: PoolrType.strong.copyWith(fontSize: 15)),
                    Text('${_shortCategory(d.category)} · $status', style: PoolrType.caption),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(l10n.perMonthShort(price), style: PoolrType.strong.copyWith(fontSize: 15)),
                  const SizedBox(height: 2),
                  GradeBadge(stampOf(d.vendor.grade), compact: true),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // "Booking software" reads as "Booking" in the row, as on the board.
  static String _shortCategory(String c) => c.replaceAll(' software', '');
}
