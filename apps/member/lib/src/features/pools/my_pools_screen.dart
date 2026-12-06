import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/dates.dart';
import '../../l10n.dart';
import '../../providers.dart';
import '../../routes.dart';
import 'pool_providers.dart';

/// Board 8. The business's pools: what needs them, live and finished.
class MyPoolsScreen extends ConsumerWidget {
  const MyPoolsScreen({super.key});

  void _notYet(BuildContext context) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.notAvailableYet)));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final pools = ref.watch(myPoolsProvider);
    final summary = ref.watch(myPoolsSummaryProvider).value;
    final user = ref.watch(currentUserProvider).value;
    final initials = (user?.fullName ?? '')
        .split(' ')
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();

    return Scaffold(
      backgroundColor: PoolrColors.mist,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(l10n.myPoolsTitle, style: PoolrType.title.copyWith(letterSpacing: 0)),
                    ),
                  ),
                  // Start a pool (10) arrives in the next update.
                  PoolrButton(
                    label: l10n.startAPool,
                    icon: LucideIcons.plus,
                    height: 44,
                    expand: false,
                    onPressed: () => _notYet(context),
                  ),
                  const SizedBox(width: 8),
                  _AccountSquare(initials: initials, onPressed: () => _notYet(context)),
                ],
              ),
            ),
            if (summary != null) _Summary(summary: summary),
            ...pools.when(
              loading: () => [
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ],
              error: (_, _) => [
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(l10n.somethingWentWrong, style: PoolrType.bodySm),
                ),
              ],
              data: (list) => _groups(context, list),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _groups(BuildContext context, List<MyPool> list) {
    final l10n = context.l10n;
    if (list.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.all(24),
          child: Text(l10n.noPoolsYet, style: PoolrType.bodySm.copyWith(color: PoolrColors.slate)),
        ),
      ];
    }
    final groups = [
      (
        l10n.groupNeedsYou,
        [
          for (final p in list)
            if (p.needsSharing) p,
        ],
      ),
      (
        l10n.groupLive,
        [
          for (final p in list)
            if (!p.isFinished && !p.needsSharing) p,
        ],
      ),
      (
        l10n.groupFinished,
        [
          for (final p in list)
            if (p.isFinished) p,
        ],
      ),
    ];
    return [
      for (final (label, pools) in groups)
        if (pools.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
            child: Semantics(
              header: true,
              child: Text(
                label.toUpperCase(),
                style: PoolrType.strong.copyWith(fontSize: 13, color: PoolrColors.slate, letterSpacing: 0.6),
              ),
            ),
          ),
          for (final (i, p) in pools.indexed)
            Padding(
              padding: EdgeInsets.fromLTRB(16, i == 0 ? 0 : 10, 16, 0),
              child: _PoolRow(myPool: p),
            ),
        ],
    ];
  }
}

class _AccountSquare extends StatelessWidget {
  const _AccountSquare({required this.initials, required this.onPressed});

  final String initials;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: context.l10n.accountTooltip,
      child: Semantics(
        button: true,
        label: context.l10n.accountTooltip,
        excludeSemantics: true,
        child: Material(
          color: PoolrColors.lightBlue,
          borderRadius: BorderRadius.circular(PoolrRadius.md),
          child: InkWell(
            borderRadius: BorderRadius.circular(PoolrRadius.md),
            onTap: onPressed,
            child: SizedBox.square(
              dimension: 44,
              child: Center(
                child: Text(initials, style: PoolrType.strong.copyWith(fontSize: 14, color: PoolrColors.blue)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Navy card: monthly total, saved this year, next payment.
class _Summary extends ConsumerWidget {
  const _Summary({required this.summary});

  final MyPoolsSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final money = ref.watch(moneyFormatProvider);
    const muted = Color(0xFFAEB8D0);
    final next = summary.nextPayment;
    Widget stat(String label, String value, Color color) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: PoolrType.small.copyWith(color: muted)),
        Text(value, style: PoolrType.priceLg.copyWith(color: color, height: 1.3)),
      ],
    );
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: PoolrColors.navy, borderRadius: BorderRadius.circular(PoolrRadius.card)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: stat(l10n.youPayMonthly, money.format(summary.monthlyTotal), PoolrColors.white)),
              const SizedBox(width: 12),
              Expanded(child: stat(l10n.savedThisYear, money.format(summary.savedThisYear), PoolrColors.onBlueMuted)),
            ],
          ),
          if (next != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.only(top: 10),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: PoolrColors.ink)),
              ),
              child: Text(
                l10n.nextPaymentLine(money.format(next.amount), next.vendorName, PoolrDates.dayMonth(next.dueAt)),
                style: PoolrType.small.copyWith(color: muted),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PoolRow extends ConsumerWidget {
  const _PoolRow({required this.myPool});

  final MyPool myPool;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final money = ref.watch(moneyFormatProvider);
    final p = myPool;
    final pool = p.pool;
    final d = pool.deal;
    final price = money.format(p.priceNow);

    final (String sub, String status, Color bg, Color fg) = p.isFinished
        ? (
            d.term.months != null && p.endedAt != null
                ? l10n.endedPoolLine(d.term.months!, PoolrDates.dayMonth(p.endedAt!))
                : l10n.endedLine(p.endedAt == null ? '' : PoolrDates.dayMonth(p.endedAt!)),
            l10n.statusEnded,
            PoolrColors.divider,
            PoolrColors.ink,
          )
        : p.needsSharing
        ? (
            l10n.poolOfToStart(pool.toStart, pool.joined, d.startAt),
            l10n.statusShareIt,
            PoolrColors.lightBlue,
            PoolrColors.blue,
          )
        : (
            pool.isFull ? l10n.livePoolFull(price, pool.joined) : l10n.livePoolLine(price, pool.joined),
            l10n.statusLive,
            PoolrColors.greenTint,
            PoolrColors.green,
          );

    return Opacity(
      opacity: p.isFinished ? 0.85 : 1,
      child: Material(
        color: PoolrColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(PoolrRadius.group),
          side: BorderSide(color: p.needsSharing ? PoolrColors.blue : PoolrColors.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(Routes.pool(pool.id)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                VendorLogo(
                  name: d.vendor.name,
                  color: p.isFinished ? PoolrColors.seatOpen : Color(d.vendor.brandColor),
                  size: 44,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(d.vendor.name, style: PoolrType.strong.copyWith(fontSize: 16)),
                      Text(sub, style: PoolrType.caption),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(PoolrRadius.pill)),
                  child: Text(status, style: PoolrType.strong.copyWith(fontSize: 12, color: fg)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
