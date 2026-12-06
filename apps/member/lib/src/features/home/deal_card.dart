import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/dates.dart';
import '../../common/grade.dart';
import '../../l10n.dart';
import '../../providers.dart';

/// A deal in "Pools filling now" (board 2): vendor, grade, all-in price,
/// saving, seat progress and the terms line.
class DealCard extends ConsumerWidget {
  const DealCard({super.key, required this.listing, this.onTap});

  final DealListing listing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final money = ref.watch(moneyFormatProvider);
    final now = ref.watch(clockProvider)();
    final d = listing.deal;
    final pool = listing.openPool;
    final lifetime = d.dealType == DealType.lifetime;
    final oneOff = d.dealType != DealType.monthly;
    final started = pool.joined >= d.startAt;
    final pct = d.startPrice.percentOff(d.normalPrice);

    final progress = started
        ? (l10n.poolForming(pool.number), PoolrColors.green)
        : lifetime
        ? (l10n.moreToUnlockLifetime(pool.toStart), PoolrColors.blue)
        : (l10n.moreToUnlockPct(pool.toStart, pct), PoolrColors.blue);

    final terms = <String>[
      if (oneOff) l10n.termsOneOff else l10n.termsMonthly,
      if (!oneOff) d.term.isRolling ? l10n.termsRolling : l10n.termsFixedPool(d.term.months!),
      if (!oneOff && d.term.isRolling)
        l10n.termsNoticeLastMonth(d.noticeDays, money.format(d.normalPrice))
      else if (!oneOff)
        l10n.termsNotice(d.noticeDays),
      if (oneOff && d.closesAt != null) l10n.termsClosesIn(PoolrDates.daysUntil(d.closesAt!, now)),
    ].join(' · ');

    return PoolrCard(
      margin: EdgeInsets.zero,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              VendorLogo(name: d.vendor.name, color: Color(d.vendor.brandColor), imageUrl: d.vendor.logoUrl),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(d.vendor.name, style: PoolrType.strong.copyWith(fontSize: 16)),
                    Text(d.vendor.tagline, style: PoolrType.caption),
                  ],
                ),
              ),
              GradeBadge(stampOf(d.vendor.grade)),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        text: money.format(d.startPrice),
                        children: [
                          TextSpan(
                            text: lifetime ? l10n.onceLifetime : l10n.perMonthAllIn,
                            style: PoolrType.bodySm.copyWith(fontWeight: FontWeight.w500, color: PoolrColors.slate),
                          ),
                        ],
                      ),
                      style: PoolrType.priceLg,
                    ),
                    const SizedBox(height: 4),
                    Text.rich(
                      TextSpan(
                        text: lifetime
                            ? l10n.usuallyPerMonth(money.format(d.normalPrice))
                            : l10n.usuallySave(money.format(d.normalPrice)),
                        children: [
                          TextSpan(
                            text: lifetime ? l10n.lifetimeDeal : l10n.savePct(pct),
                            style: const TextStyle(color: PoolrColors.green, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                      style: PoolrType.caption,
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  SeatDots(joined: pool.joined, startAt: started ? pool.joined + 1 : d.startAt, maxSeats: d.maxSeats),
                  const SizedBox(height: 6),
                  Text(progress.$1, style: PoolrType.strong.copyWith(fontSize: 12, color: progress.$2)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 12),
          Text(terms, style: PoolrType.small),
        ],
      ),
    );
  }
}
