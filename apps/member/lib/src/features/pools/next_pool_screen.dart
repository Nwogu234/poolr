import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/async_page.dart';
import '../../common/grade.dart';
import '../../l10n.dart';
import '../../providers.dart';
import '../../routes.dart';
import '../deals/deal_screen.dart';
import 'next_pool_providers.dart';
import 'pledge_sheet.dart';

/// Board "Next pool" (4c). The pool the member wanted is full; the next
/// joiner starts a new pool with the same prices and terms, or the member
/// can ask to hear if a seat frees up.
class NextPoolScreen extends ConsumerWidget {
  const NextPoolScreen({super.key, required this.dealId, this.orElse});

  final String dealId;

  /// Shown when there is no full pool; defaults to the deal page.
  final Widget Function()? orElse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncPage<NextPoolOffer?>(
      value: ref.watch(nextPoolProvider(dealId)),
      // No full pool any more (e.g. a seat freed up): the normal deal page.
      builder: (offer) => offer == null ? (orElse?.call() ?? DealScreen(dealId: dealId)) : NextPoolPage(offer: offer),
    );
  }
}

class NextPoolPage extends ConsumerStatefulWidget {
  const NextPoolPage({super.key, required this.offer});

  final NextPoolOffer offer;

  @override
  ConsumerState<NextPoolPage> createState() => _NextPoolPageState();
}

class _NextPoolPageState extends ConsumerState<NextPoolPage> {
  var _sending = false;

  Future<void> _joinWaitlist() async {
    final deal = widget.offer.deal;
    setState(() => _sending = true);
    try {
      await ref.read(nextPoolRepositoryProvider).joinWaitlist(deal.id);
      ref.invalidate(nextPoolProvider(deal.id));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.nextPoolListFailed)));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _join() => showPledgeSheet(
    context,
    DealListing(deal: widget.offer.deal, openPool: widget.offer.openPool, fullPoolNumber: widget.offer.full.number),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final money = ref.watch(moneyFormatProvider);
    final offer = widget.offer;
    final d = offer.deal;
    final pool = offer.openPool;
    final full = offer.full;
    final sizes = d.tierPrices.keys.toList()..sort();
    // The next price this pool unlocks: the start tier, or the next tier once started.
    final nextSize = sizes.firstWhere((s) => s > pool.joined, orElse: () => sizes.last);
    final nextPrice = d.tierPrices[nextSize]!;
    final toNext = (nextSize - pool.joined).clamp(0, d.maxSeats);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final body = PoolrType.bodySm.copyWith(height: 1.45);

    return Scaffold(
      backgroundColor: PoolrColors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Row(
                children: [
                  PoolrIconButton(
                    icon: LucideIcons.chevronLeft,
                    tooltip: l10n.back,
                    muted: true,
                    onPressed: () => context.canPop() ? context.pop() : context.go(Routes.deal(d.id)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(d.vendor.name, style: PoolrType.strong.copyWith(fontSize: 14)),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(color: PoolrColors.mist, borderRadius: BorderRadius.circular(12)),
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: l10n.poolFullLead(full.number),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          TextSpan(text: l10n.poolFullBody(full.seats, money.format(full.price), pool.number)),
                        ],
                      ),
                      style: body,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            text: money.format(d.startPrice),
                            children: [
                              TextSpan(
                                text: l10n.priceAtSize(d.startAt),
                                style: PoolrType.medium.copyWith(fontSize: 14, color: PoolrColors.slate),
                              ),
                            ],
                          ),
                          style: PoolrType.hero,
                        ),
                      ),
                      _GradePill(stampOf(d.vendor.grade)),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.usuallyDownTo(money.format(d.normalPrice), money.format(d.bestPrice), d.maxSeats),
                    style: PoolrType.bodySm.copyWith(color: PoolrColors.slate),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: PoolrColors.paleBlue,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: PoolrColors.blue, width: 1.5),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l10n.poolJoined(pool.number, pool.joined), style: PoolrType.strong.copyWith(fontSize: 15)),
                        const SizedBox(height: 10),
                        SeatDots(joined: pool.joined, startAt: d.startAt, maxSeats: d.maxSeats, size: 22, gap: 6),
                        if (!pool.isFull) ...[
                          const SizedBox(height: 8),
                          Text(
                            l10n.moreToUnlockPricePct(
                              toNext,
                              money.format(nextPrice),
                              nextPrice.percentOff(d.normalPrice),
                            ),
                            style: PoolrType.strong.copyWith(fontSize: 13, color: PoolrColors.blue),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: PoolrColors.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l10n.waitForSeatTitle, style: PoolrType.strong.copyWith(fontSize: 14, height: 1.45)),
                        Text(
                          l10n.waitForSeatBody(money.format(full.price)),
                          style: PoolrType.bodySm.copyWith(color: PoolrColors.ink, height: 1.45),
                        ),
                        if (offer.waiting)
                          Text(
                            l10n.nextPoolOnList,
                            style: PoolrType.strong.copyWith(fontSize: 13, height: 1.45, color: PoolrColors.blue),
                          )
                        else
                          PoolrLink(label: l10n.tellMeSeat, fontSize: 13, onPressed: _sending ? null : _joinWaitlist),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(l10n.mergeNote(pool.number, d.vendor.name), style: PoolrType.caption.copyWith(height: 1.5)),
                ],
              ),
            ),
            Container(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 24 + bottom),
              decoration: const BoxDecoration(
                color: PoolrColors.white,
                border: Border(top: BorderSide(color: PoolrColors.line)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PoolrButton(label: l10n.joinPoolNumber(pool.number), onPressed: _join),
                  const SizedBox(height: 7),
                  Text(l10n.nobodyCharged(d.startAt), textAlign: TextAlign.center, style: PoolrType.small),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The board's grade label on this page: blue outline, blue text.
class _GradePill extends StatelessWidget {
  const _GradePill(this.grade);

  final StampGrade grade;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Poolr grade: ${grade.label}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(PoolrRadius.pill),
          border: Border.all(color: PoolrColors.blue, width: 1.5),
        ),
        child: Text(grade.label, style: PoolrType.strong.copyWith(fontSize: 12, color: PoolrColors.blue)),
      ),
    );
  }
}
