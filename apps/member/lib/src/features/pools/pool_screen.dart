import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/async_page.dart';
import '../../common/dates.dart';
import '../../l10n.dart';
import '../../providers.dart';
import '../../routes.dart';
import '../../widgets/dashed_circle.dart';
import 'pool_providers.dart';
import 'seat_open_view.dart';
import 'share_sheet.dart';

/// Board 9. One of my pools: progress, price, members, comments, payments.
class PoolScreen extends ConsumerWidget {
  const PoolScreen({super.key, required this.poolId});

  final String poolId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncPage<MyPool>(
      value: ref.watch(myPoolProvider(poolId)),
      background: PoolrColors.mist,
      builder: (p) {
        // Board 9d: a live pool where another business is leaving.
        final outlook = p.pool.status == PoolStatus.live ? ref.watch(poolOutlookProvider(p.pool.id)).value : null;
        if (outlook?.leaver != null) return SeatOpenView(myPool: p, outlook: outlook!);
        return _PoolBody(myPool: p);
      },
    );
  }
}

class _PoolBody extends ConsumerWidget {
  const _PoolBody({required this.myPool});

  final MyPool myPool;

  void _notYet(BuildContext context) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.notAvailableYet)));

  Future<void> _cancelPledge(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l10n.cancelPledgeTitle),
        content: Text(l10n.cancelPledgeBody(myPool.pool.deal.vendor.name)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l10n.keepMyPledge)),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(l10n.cancelMyPledge)),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final router = GoRouter.of(context);
    await ref.read(poolsRepositoryProvider).cancelPledge(myPool.seatId);
    router.go(Routes.pools);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final money = ref.watch(moneyFormatProvider);
    final card = ref.watch(defaultCardProvider).value;
    final p = myPool;
    final pool = p.pool;
    final d = pool.deal;
    final sizes = d.tierPrices.keys.toList()..sort();
    final forming = pool.status == PoolStatus.forming;
    final current = forming ? 0 : sizes.lastIndexWhere((s) => s <= pool.joined).clamp(0, sizes.length - 1);

    return Scaffold(
      backgroundColor: PoolrColors.mist,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            ScreenHeader(
              title: l10n.poolTitle(d.vendor.name),
              subtitle: l10n.startedByLine(pool.startedBy),
              backTooltip: l10n.backToMyPools,
              titleStyle: PoolrType.heading,
              onBack: () => context.canPop() ? context.pop() : context.go(Routes.pools),
            ),
            _Hero(myPool: p, onInvite: () => showShareSheet(context, p)),
            _Card(
              title: l10n.yourPrice,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TierPrices(
                    tiers: [
                      for (final s in sizes) PriceTier(label: l10n.tierAt(s), price: money.format(d.tierPrices[s]!)),
                    ],
                    highlighted: current,
                  ),
                  if (forming && card != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      l10n.chargedWhenStarts(money.format(d.startPrice), PoolrDates.ordinal(d.startAt), card.last4),
                      style: PoolrType.caption.copyWith(height: 1.45),
                    ),
                  ],
                ],
              ),
            ),
            _Card(
              title: l10n.whosIn,
              child: _Members(pool: pool),
            ),
            _CommentsPreview(poolId: pool.id, onMic: () => _notYet(context)),
            _Payments(seatId: p.seatId),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(
                children: [
                  _LinkRow(
                    label: l10n.poolTerms,
                    trailing: const Icon(LucideIcons.chevronRight, size: 18, color: PoolrColors.slate),
                    onTap: () => context.push(Routes.deal(d.id)),
                  ),
                  // Off-canvas (no board): feedback on the vendor.
                  if (p.seatStatus == SeatStatus.active || p.seatStatus == SeatStatus.leaving) ...[
                    const SizedBox(height: 10),
                    _LinkRow(
                      label: l10n.feedbackGiveOn(d.vendor.name),
                      trailing: const Icon(LucideIcons.chevronRight, size: 18, color: PoolrColors.slate),
                      onTap: () => context.push(Routes.feedback(pool.id)),
                    ),
                  ],
                  if (p.seatStatus == SeatStatus.active) ...[
                    const SizedBox(height: 10),
                    _LinkRow(
                      label: l10n.leaveThisPool,
                      trailing: const Icon(LucideIcons.chevronRight, size: 18, color: PoolrColors.slate),
                      onTap: () => context.push(Routes.leave(pool.id)),
                    ),
                  ],
                  if (p.seatStatus == SeatStatus.pledged) ...[
                    const SizedBox(height: 10),
                    _LinkRow(
                      label: l10n.cancelMyPledge,
                      trailing: Text(
                        l10n.freeUntilPoolStarts,
                        style: PoolrType.medium.copyWith(fontSize: 12, color: PoolrColors.slate),
                      ),
                      onTap: () => _cancelPledge(context, ref),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// White card with an h2 title, as on the pool page.
class _Card extends StatelessWidget {
  const _Card({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return PoolrCard(title: title, child: child);
  }
}

/// Blue hero: progress to start, five seat bars and "Invite a business".
class _Hero extends ConsumerWidget {
  const _Hero({required this.myPool, required this.onInvite});

  final MyPool myPool;
  final VoidCallback onInvite;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final money = ref.watch(moneyFormatProvider);
    final pool = myPool.pool;
    final d = pool.deal;
    final forming = pool.status == PoolStatus.forming;
    final start = d.startPrice;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: PoolrColors.blue, borderRadius: BorderRadius.circular(PoolrRadius.hero)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            forming ? l10n.waitingToStart : l10n.poolLiveHero(pool.joined),
            style: PoolrType.caption.copyWith(color: PoolrColors.onBlueMuted),
          ),
          const SizedBox(height: 2),
          Text(
            forming
                ? l10n.heroToUnlock(pool.toStart, money.format(start), start.percentOff(d.normalPrice))
                : l10n.heroPaying(money.format(myPool.priceNow)),
            style: PoolrType.screenTitle.copyWith(color: PoolrColors.white, height: 1.15),
          ),
          const SizedBox(height: 14),
          HeroSeatBar(joined: pool.joined, startAt: d.startAt, maxSeats: d.maxSeats),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final t in [l10n.heroJoined(pool.joined), l10n.heroStartsAt(d.startAt), l10n.heroFullAt(d.maxSeats)])
                Text(t, style: PoolrType.small.copyWith(color: PoolrColors.onBlueMuted)),
            ],
          ),
          if (!pool.isFull) ...[
            const SizedBox(height: 14),
            PoolrButton(
              label: l10n.inviteABusiness,
              icon: LucideIcons.userPlus,
              variant: PoolrButtonVariant.onBlue,
              height: 48,
              onPressed: onInvite,
            ),
          ],
        ],
      ),
    );
  }
}

class _Members extends ConsumerWidget {
  const _Members({required this.pool});

  final Pool pool;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final now = ref.watch(clockProvider)();
    final open = (pool.deal.startAt - pool.joined).clamp(0, pool.deal.maxSeats);
    final rows = <Widget>[
      for (final m in pool.members)
        _MemberRow(
          avatar: InitialsAvatar(
            initials: m.initials,
            background: m.isYou ? PoolrColors.avatarBlue : PoolrColors.onBlueMuted,
            foreground: m.isYou ? PoolrColors.navy : PoolrColors.blue,
          ),
          title: Text(m.businessName, style: PoolrType.strong.copyWith(fontSize: 14)),
          subtitle: m.startedPool
              ? l10n.startedThePool(PoolrDates.dayMonthShort(m.joinedAt))
              : PoolrDates.sameDay(m.joinedAt, now)
              ? l10n.joinedToday
              : l10n.joinedOn(PoolrDates.dayMonthShort(m.joinedAt)),
        ),
      for (var i = 0; i < open; i++)
        _MemberRow(
          avatar: const DashedCircle(size: 34),
          title: Text(l10n.openSeat, style: PoolrType.bodySm.copyWith(color: PoolrColors.slate)),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, r) in rows.indexed)
          Container(
            decoration: BoxDecoration(
              border: i == 0 ? null : const Border(top: BorderSide(color: PoolrColors.divider)),
            ),
            child: r,
          ),
        const SizedBox(height: 6),
        Text(l10n.membersPrivacy, style: PoolrType.small),
      ],
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({required this.avatar, required this.title, this.subtitle});

  final Widget avatar;
  final Widget title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            avatar,
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  title,
                  if (subtitle != null) Text(subtitle!, style: PoolrType.small),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The two latest top-level comments, a link to all, and the comment box.
class _CommentsPreview extends ConsumerWidget {
  const _CommentsPreview({required this.poolId, required this.onMic});

  final String poolId;
  final VoidCallback onMic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final thread = ref.watch(poolCommentsProvider(poolId)).value;
    final comments = thread?.comments ?? const <PoolComment>[];
    final top = comments.where((c) => c.parentId == null).take(2).toList();
    void open() => context.push(Routes.comments(poolId));
    return PoolrCard(
      title: l10n.commentsTitle,
      trailing: comments.isEmpty
          ? null
          : PoolrLink(label: l10n.seeAllCount(comments.length), fontSize: 13, onPressed: open),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, c) in top.indexed) ...[
            if (i > 0) const SizedBox(height: 10),
            Text(c.authorLabel, style: PoolrType.strong.copyWith(fontSize: 14, height: 1.45)),
            Text(c.body, style: PoolrType.bodySm.copyWith(color: PoolrColors.ink, height: 1.45)),
            Builder(
              builder: (context) {
                final replies = comments.where((r) => r.parentId == c.id).length;
                if (replies == 0) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    l10n.replyCount(replies),
                    style: PoolrType.strong.copyWith(fontSize: 12, color: PoolrColors.blue),
                  ),
                );
              },
            ),
          ],
          const SizedBox(height: 12),
          Semantics(
            button: true,
            label: l10n.addAComment,
            child: InkWell(
              onTap: open,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                height: 44,
                padding: const EdgeInsets.only(left: 12, right: 6),
                decoration: BoxDecoration(
                  border: Border.all(color: PoolrColors.field),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: ExcludeSemantics(
                        child: Text(l10n.addAComment, style: PoolrType.bodySm.copyWith(color: PoolrColors.seatOpen)),
                      ),
                    ),
                    // Dictation is a helper only; it arrives later.
                    PoolrIconButton(
                      icon: LucideIcons.mic,
                      tooltip: l10n.dictateComment,
                      size: 34,
                      tinted: true,
                      onPressed: onMic,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Payments extends ConsumerWidget {
  const _Payments({required this.seatId});

  final String seatId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final money = ref.watch(moneyFormatProvider);
    final payments = ref.watch(poolPaymentsProvider(seatId)).value ?? const <PoolPayment>[];
    return PoolrCard(
      title: l10n.paymentsTitle,
      child: payments.isEmpty
          ? Text(l10n.noPaymentsYet, style: PoolrType.bodySm.copyWith(color: PoolrColors.slate))
          : Column(
              children: [
                for (final pay in payments)
                  TermRow(
                    label: PoolrDates.dayMonth(pay.paidAt),
                    value: money.format(pay.amount),
                    first: pay == payments.first,
                  ),
              ],
            ),
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({required this.label, required this.trailing, required this.onTap});

  final String label;
  final Widget trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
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
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Expanded(child: Text(label, style: PoolrType.strong.copyWith(fontSize: 14))),
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}
