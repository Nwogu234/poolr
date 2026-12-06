import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/async_page.dart';
import '../../common/dates.dart';
import '../../common/grade.dart';
import '../../l10n.dart';
import '../../providers.dart';
import '../../routes.dart';
import '../pools/pledge_sheet.dart';
import 'deal_providers.dart';

/// Opens a deal: the deal page (board 3), the lifetime deal page, or the
/// "pool is full, join the next one" page (board 4c) when the pool the
/// member saw has just filled.
class DealScreen extends ConsumerWidget {
  const DealScreen({super.key, required this.dealId});

  final String dealId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncPage<DealListing>(
      value: ref.watch(dealListingProvider(dealId)),
      background: PoolrColors.mist,
      builder: (listing) {
        if (listing.fullPoolNumber != null) return NextPoolView(listing: listing);
        if (listing.deal.dealType == DealType.lifetime) return LifetimeDealView(listing: listing);
        return DealView(listing: listing);
      },
    );
  }
}

/// The highlighted tier: the starting tier while forming, else the tier
/// everyone pays now.
int _currentTier(Deal d, int joined) {
  final sizes = d.tierPrices.keys.toList()..sort();
  if (joined < d.startAt) return 0;
  return sizes.lastIndexWhere((s) => s <= joined).clamp(0, sizes.length - 1);
}

void _notYet(BuildContext context) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.notAvailableYet)));

/// Board 3. A monthly deal: price and tiers, the terms up front, the
/// Stamp of Trust and what you get.
class DealView extends ConsumerWidget {
  const DealView({super.key, required this.listing});

  final DealListing listing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final money = ref.watch(moneyFormatProvider);
    final d = listing.deal;
    final v = d.vendor;
    final pool = listing.openPool;
    final sizes = d.tierPrices.keys.toList()..sort();
    final yearly = Money((d.normalPrice.minor - d.startPrice.minor) * 12, d.normalPrice.currency);
    final started = pool.joined >= d.startAt;

    return Scaffold(
      backgroundColor: PoolrColors.mist,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: Row(
                      children: [
                        PoolrIconButton(
                          icon: LucideIcons.chevronLeft,
                          tooltip: l10n.back,
                          onPressed: () => context.canPop() ? context.pop() : context.go(Routes.deals),
                        ),
                        const Spacer(),
                        // Share (9b) arrives with the pool screens.
                        PoolrIconButton(
                          icon: LucideIcons.share,
                          tooltip: l10n.shareTooltip,
                          onPressed: () => _notYet(context),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                    child: Row(
                      children: [
                        VendorLogo(name: v.name, color: Color(v.brandColor), size: 60),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Semantics(header: true, child: Text(v.name, style: PoolrType.priceLg)),
                              Text(v.tagline, style: PoolrType.bodySm.copyWith(color: PoolrColors.slate)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  PoolrCard(
                    margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(money.format(d.startPrice), style: PoolrType.priceXl),
                            const SizedBox(width: 8),
                            Text(l10n.perMonthAllInLong, style: PoolrType.bodySm.copyWith(color: PoolrColors.slate)),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text.rich(
                          TextSpan(
                            text: l10n.usuallySave(money.format(d.normalPrice)),
                            children: [
                              TextSpan(
                                text: l10n.saveAYear(money.format(yearly)),
                                style: const TextStyle(color: PoolrColors.green, fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                          style: PoolrType.bodySm.copyWith(color: PoolrColors.slate),
                        ),
                        const SizedBox(height: 14),
                        PoolProgressBar(value: pool.joined / d.maxSeats),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                started
                                    ? l10n.joinedStarted(pool.joined)
                                    : l10n.joinedToUnlock(pool.joined, pool.toStart, money.format(d.startPrice)),
                                style: PoolrType.strong.copyWith(fontSize: 13, color: PoolrColors.blue),
                              ),
                            ),
                            Text(l10n.maxSeats(d.maxSeats), style: PoolrType.caption),
                          ],
                        ),
                        const SizedBox(height: 14),
                        TierPrices(
                          tiers: [
                            for (final s in sizes)
                              PriceTier(label: l10n.tierIn(s), price: money.format(d.tierPrices[s]!)),
                          ],
                          highlighted: _currentTier(d, pool.joined),
                        ),
                        const SizedBox(height: 12),
                        Text(l10n.dealFreeToJoin(d.startAt), style: PoolrType.caption.copyWith(height: 1.45)),
                      ],
                    ),
                  ),
                  PoolrCard(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 10, bottom: 6),
                          child: Semantics(header: true, child: Text(l10n.termsUpFront, style: PoolrType.cardTitle)),
                        ),
                        TermRow(label: l10n.termBilling, value: l10n.billingMonthly),
                        TermRow(
                          label: l10n.termLength,
                          value: d.term.isRolling
                              ? l10n.lengthRolling
                              : l10n.lengthFixed(d.term.months!, money.format(d.priceAfter ?? d.normalPrice)),
                        ),
                        TermRow(
                          label: l10n.termLeaving,
                          value: d.term.isRolling
                              ? l10n.leavingRolling(d.noticeDays)
                              : l10n.leavingFixed(d.term.months!),
                        ),
                        // 1 month paid by the leaver + up to 2 from Poolr's price guarantee (admin Rules).
                        TermRow(label: l10n.termIfLeaves, value: l10n.ifLeavesValue(3)),
                        TermRow(label: l10n.termData, value: l10n.dataValue),
                        TermRow(label: l10n.termHidden, value: l10n.hiddenValue),
                      ],
                    ),
                  ),
                  StampCard(vendor: v),
                  if (d.included.isNotEmpty)
                    PoolrCard(
                      margin: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                      title: l10n.whatYouGet,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [for (final item in d.included) _Bullet(item)],
                      ),
                    )
                  else
                    const SizedBox(height: 20),
                ],
              ),
            ),
            BottomActionBar(
              child: Row(
                children: [
                  _OutlinedSquare(
                    icon: LucideIcons.userPlus,
                    tooltip: l10n.inviteBusinessTooltip,
                    onPressed: () => _notYet(context),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PoolrButton(
                      label: l10n.joinThePool,
                      subtitle: l10n.freeUntilStarts,
                      onPressed: () => showPledgeSheet(context, listing),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Poolr Stamp of Trust" card on the deal page; opens the vendor profile.
class StampCard extends StatelessWidget {
  const StampCard({super.key, required this.vendor});

  final Vendor vendor;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final v = vendor;
    final meta = v.isInspected && v.lastInspected != null
        ? l10n.stampInspectedSince(
            PoolrDates.monthYear(v.lastInspected!),
            v.onPoolrSince == null ? '' : PoolrDates.month(v.onPoolrSince!, relativeTo: v.lastInspected),
          )
        : v.firstInspectionDue == null
        ? null
        : l10n.firstInspectionDue(PoolrDates.monthYear(v.firstInspectionDue!));
    return PoolrCard(
      onTap: () => context.push(Routes.vendor(v.id)),
      title: l10n.stampTitle,
      trailing: GradeBadge(stampOf(v.grade), large: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (meta != null)
            Transform.translate(
              offset: const Offset(0, -6),
              child: Text(meta, style: PoolrType.caption),
            ),
          if (v.strengths.isNotEmpty || v.weaknesses.isNotEmpty) ...[
            const SizedBox(height: 6),
            for (final s in v.strengths) ...[PointLine(text: s, positive: true), const SizedBox(height: 8)],
            for (final s in v.weaknesses) ...[PointLine(text: s, positive: false), const SizedBox(height: 8)],
          ],
          if (v.isInspected) ...[
            const SizedBox(height: 4),
            Text(l10n.readFullReport, style: PoolrType.strong.copyWith(fontSize: 14, color: PoolrColors.blue)),
          ],
        ],
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final style = PoolrType.bodySm.copyWith(color: PoolrColors.ink, height: 1.7);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 18, child: Text('•', style: style)),
        Expanded(child: Text(text, style: style)),
      ],
    );
  }
}

/// 52px outlined square button beside the main action ("Invite a business").
class _OutlinedSquare extends StatelessWidget {
  const _OutlinedSquare({required this.icon, required this.tooltip, required this.onPressed});

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return PoolrIconButton(icon: icon, tooltip: tooltip, onPressed: onPressed, size: 52);
  }
}

/// The white header used by the lifetime and full-pool pages: muted back
/// button and a small bold title.
class _SmallHeader extends StatelessWidget {
  const _SmallHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
      child: Row(
        children: [
          PoolrIconButton(
            icon: LucideIcons.chevronLeft,
            tooltip: context.l10n.back,
            muted: true,
            onPressed: () => context.canPop() ? context.pop() : context.go(Routes.deals),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Semantics(header: true, child: Text(title, style: PoolrType.strong.copyWith(fontSize: 14))),
          ),
        ],
      ),
    );
  }
}

/// White page with a scrolling body and a pinned action with a caption.
class _WhitePage extends StatelessWidget {
  const _WhitePage({
    required this.title,
    required this.children,
    required this.action,
    required this.caption,
    required this.onAction,
  });

  final String title;
  final List<Widget> children;
  final String action;
  final String caption;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: PoolrColors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _SmallHeader(title: title),
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 20), children: children),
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
                  PoolrButton(label: action, onPressed: onAction),
                  const SizedBox(height: 7),
                  Text(caption, textAlign: TextAlign.center, style: PoolrType.small),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small light-blue letter tile (lifetime page, onboarding matches).
class _LetterTile extends StatelessWidget {
  const _LetterTile(this.name);

  final String name;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: 52,
        height: 52,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: PoolrColors.lightBlue, borderRadius: BorderRadius.circular(14)),
        child: Text(
          name.characters.first.toUpperCase(),
          style: PoolrType.strong.copyWith(fontSize: 22, fontWeight: FontWeight.w800, color: PoolrColors.blue),
        ),
      ),
    );
  }
}

/// Lifetime deal page: one-off price, the exact lifetime promise.
class LifetimeDealView extends ConsumerWidget {
  const LifetimeDealView({super.key, required this.listing});

  final DealListing listing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final money = ref.watch(moneyFormatProvider);
    final now = ref.watch(clockProvider)();
    final d = listing.deal;
    final v = d.vendor;
    final pool = listing.openPool;
    final price = d.startPrice;
    final months = (price.minor / d.normalPrice.minor).ceil();
    final days = d.closesAt == null ? 0 : PoolrDates.daysUntil(d.closesAt!, now);
    final promise = d.lifetimePromise;

    return _WhitePage(
      title: l10n.lifetimeDealTitle,
      action: l10n.joinForFree,
      onAction: () => showPledgeSheet(context, listing),
      caption: l10n.lifetimeCharge(money.format(price), PoolrDates.ordinal(d.startAt)),
      children: [
        Row(
          children: [
            _LetterTile(v.name),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(header: true, child: Text(v.name, style: PoolrType.strong.copyWith(fontSize: 18))),
                  Text(v.tagline, style: PoolrType.caption),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text.rich(
          TextSpan(
            text: '${money.format(price)} ',
            children: [
              TextSpan(
                text: l10n.onceAllIn,
                style: PoolrType.medium.copyWith(fontSize: 15, color: PoolrColors.slate),
              ),
            ],
          ),
          style: PoolrType.priceXl.copyWith(fontSize: 34),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.paysForItself(money.format(d.normalPrice), months),
          style: PoolrType.bodySm.copyWith(color: PoolrColors.slate),
        ),
        if (pool.joined < d.startAt) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: PoolrColors.lightBlue, borderRadius: BorderRadius.circular(12)),
            child: Text(
              l10n.lifetimeProgress(days, pool.joined, pool.toStart),
              style: PoolrType.strong.copyWith(fontSize: 14, color: PoolrColors.blue),
            ),
          ),
        ],
        if (promise != null) ...[
          const SizedBox(height: 20),
          Semantics(
            header: true,
            child: Text(l10n.lifetimeMeansTitle, style: PoolrType.cardTitle.copyWith(fontSize: 18)),
          ),
          const SizedBox(height: 4),
          Text(l10n.lifetimeMeansSub(v.name), style: PoolrType.caption),
          const SizedBox(height: 6),
          for (final (label, text) in [
            (l10n.promiseFeatures, promise.features),
            (l10n.promiseLimits, promise.limits),
            (l10n.promiseUpdates, promise.updates),
            (l10n.promiseSupport, promise.support),
            (l10n.promiseIfTheyClose, promise.ifTheyClose),
            (l10n.promiseNotIncluded, promise.notIncluded),
          ])
            MergeSemantics(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: PoolrColors.divider)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 96,
                      child: Text(label, style: PoolrType.strong.copyWith(fontSize: 14, height: 1.4)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(text, style: PoolrType.bodySm.copyWith(color: PoolrColors.ink, height: 1.4)),
                    ),
                  ],
                ),
              ),
            ),
        ],
        const SizedBox(height: 16),
        _StampLine(vendor: v),
      ],
    );
  }
}

/// One-line Stamp of Trust summary in a bordered box; opens the profile.
class _StampLine extends StatelessWidget {
  const _StampLine({required this.vendor});

  final Vendor vendor;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final v = vendor;
    final text = v.isInspected && v.lastInspected != null
        ? l10n.stampInspectedHeader(PoolrDates.monthYear(v.lastInspected!))
        : v.firstInspectionDue != null
        ? l10n.firstInspectionDue(PoolrDates.monthYear(v.firstInspectionDue!))
        : '';
    return Material(
      color: PoolrColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: PoolrColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(Routes.vendor(v.id)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              GradeBadge(stampOf(v.grade), compact: true),
              const SizedBox(width: 10),
              Expanded(
                child: Text(text, style: PoolrType.caption.copyWith(color: PoolrColors.ink)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Board 4c. The pool the member saw is full; the next joiner starts a
/// new pool with the same prices and terms.
class NextPoolView extends ConsumerWidget {
  const NextPoolView({super.key, required this.listing});

  final DealListing listing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final money = ref.watch(moneyFormatProvider);
    final d = listing.deal;
    final pool = listing.openPool;
    final full = listing.fullPoolNumber!;
    final sizes = d.tierPrices.keys.toList()..sort();
    final best = d.bestPrice;
    // The next price this pool unlocks: the start tier, or the next tier once started.
    final nextSize = sizes.firstWhere((s) => s > pool.joined, orElse: () => sizes.last);
    final nextPrice = d.tierPrices[nextSize]!;
    final toNext = (nextSize - pool.joined).clamp(0, d.maxSeats);

    return _WhitePage(
      title: d.vendor.name,
      action: l10n.joinPoolNumber(pool.number),
      onAction: () => showPledgeSheet(context, listing),
      caption: l10n.nobodyCharged(d.startAt),
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(color: PoolrColors.mist, borderRadius: BorderRadius.circular(12)),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: l10n.poolFullLead(full),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: l10n.poolFullBody(d.maxSeats, money.format(best), pool.number)),
              ],
            ),
            style: PoolrType.bodySm.copyWith(height: 1.45),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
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
            GradeBadge(stampOf(d.vendor.grade), compact: true),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          l10n.usuallyDownTo(money.format(d.normalPrice), money.format(best), d.maxSeats),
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
              const SizedBox(height: 8),
              if (!pool.isFull)
                Text(
                  l10n.moreToUnlockPricePct(toNext, money.format(nextPrice), nextPrice.percentOff(d.normalPrice)),
                  style: PoolrType.strong.copyWith(fontSize: 13, color: PoolrColors.blue),
                ),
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
                l10n.waitForSeatBody(money.format(best)),
                style: PoolrType.bodySm.copyWith(color: PoolrColors.ink, height: 1.45),
              ),
              // The seat waiting list arrives with the pool screens.
              PoolrLink(label: l10n.tellMeSeat, fontSize: 13, onPressed: () => _notYet(context)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(l10n.mergeNote(pool.number, d.vendor.name), style: PoolrType.caption.copyWith(height: 1.5)),
      ],
    );
  }
}
