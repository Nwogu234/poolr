import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/async_page.dart';
import '../../common/portal_widgets.dart';
import '../../providers.dart';
import '../../routes.dart';
import '../../shell/portal_shell.dart';
import 'dashboard_data.dart';
import 'dashboard_repository.dart';

/// Board V2. Dashboard: greeting, Stamp of Trust, key figures, pools that
/// need the vendor, next payouts and what members said this month.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final vendor = ref.watch(vendorIdentityProvider);
    final greeting = now.hour < 12
        ? 'Good morning'
        : now.hour < 18
        ? 'Good afternoon'
        : 'Good evening';

    return AsyncPage(
      value: ref.watch(dashboardDataProvider),
      onRetry: () => ref.invalidate(vendorDashboardProvider),
      data: (data) => PortalPage(
        children: [
          PortalHeading(
            kicker: DateFormat('EEEE d MMMM').format(now),
            title: '$greeting, ${vendor.shortName}',
            action: _BlueButton(label: 'Edit your deal', onPressed: () => context.go(Routes.deal)),
          ),
          const SizedBox(height: 20),
          _TrustCard(trust: data.trust),
          const SizedBox(height: 16),
          _StatsGrid(stats: data.stats),
          const SizedBox(height: 16),
          if (data.payouts case final payouts?)
            _FlexRow(
              gap: 16,
              // CSS flex: 2 1 520px and 1 1 280px (content box, so +42 each).
              bases: const [562, 322],
              grows: const [2, 1],
              children: [
                _PoolsCard(count: data.poolCount, pools: data.pools),
                _PayoutsCard(payouts: payouts),
              ],
            )
          else
            // Support role: no money, so no payouts card.
            _PoolsCard(count: data.poolCount, pools: data.pools),
          if (data.quotes.isNotEmpty) ...[const SizedBox(height: 16), _QuotesCard(quotes: data.quotes)],
        ],
      ),
    );
  }
}

Color _toneColor(DashTone tone) => switch (tone) {
  DashTone.blue => PoolrColors.blue,
  DashTone.green => PoolrColors.green,
  DashTone.amber => PoolrColors.amber,
  DashTone.slate => PoolrColors.slate,
};

final _big = PortalType.big.copyWith(height: 1.1);
final _h2 = PortalType.cardTitle;

/// Browser 'normal' line height for DM Sans, as the board renders it.
const _lh = 1.3;

/// Lays children out like a CSS flex row with wrap: on one line when their
/// bases fit (sharing the free space by grow, equal heights), else stacked.
class _FlexRow extends StatelessWidget {
  const _FlexRow({required this.gap, required this.bases, required this.grows, required this.children});

  final double gap;
  final List<double> bases;
  final List<int> grows;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final total = bases.fold<double>(0, (a, b) => a + b) + gap * (children.length - 1);
        if (c.maxWidth < total) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i++) ...[if (i > 0) SizedBox(height: gap), children[i]],
            ],
          );
        }
        final free = c.maxWidth - total;
        final growSum = grows.fold<int>(0, (a, b) => a + b);
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) SizedBox(width: gap),
                SizedBox(width: bases[i] + free * grows[i] / growSum, child: children[i]),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Lays children out like a CSS grid with repeat(auto-fit, minmax(min, 1fr)):
/// equal columns, equal heights within a row.
class _AutoGrid extends StatelessWidget {
  const _AutoGrid({required this.minWidth, required this.children});

  final double minWidth;
  final List<Widget> children;

  static const _gap = 16.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final fit = ((c.maxWidth + _gap) / (minWidth + _gap)).floor().clamp(1, children.length);
        final rows = <Widget>[];
        for (var start = 0; start < children.length; start += fit) {
          if (start > 0) rows.add(const SizedBox(height: _gap));
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = start; i < start + fit; i++) ...[
                    if (i > start) const SizedBox(width: _gap),
                    Expanded(child: i < children.length ? children[i] : const SizedBox()),
                  ],
                ],
              ),
            ),
          );
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
      },
    );
  }
}

/// The 44 high blue "Edit your deal" button (14 bold, 18 side padding).
class _BlueButton extends StatelessWidget {
  const _BlueButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: Material(
        color: PoolrColors.blue,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          highlightColor: PoolrColors.deepBlue,
          splashColor: PoolrColors.deepBlue,
          child: SizedBox(
            height: 44,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Center(
                widthFactor: 1,
                child: Text(label, style: PoolrType.strong.copyWith(fontSize: 14, color: PoolrColors.white)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bold blue text link with a 44 high tap area that does not change layout.
class _Link extends StatelessWidget {
  const _Link({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      link: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Text(
            label,
            style: PoolrType.strong.copyWith(fontSize: 14, height: _lh, color: PoolrColors.blue),
          ),
        ),
      ),
    );
  }
}

class _TrustCard extends StatelessWidget {
  const _TrustCard({required this.trust});

  final TrustSummary trust;

  @override
  Widget build(BuildContext context) {
    final meter = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Your Stamp of Trust', style: PortalType.kicker.copyWith(height: _lh)),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(trust.grade, style: _big.copyWith(color: PoolrColors.blue)),
            const SizedBox(width: 10),
            Text(
              '${trust.score} / 100',
              style: PoolrType.bodyMd.copyWith(height: _lh, color: PoolrColors.slate),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Semantics(
          label: trust.nextGrade == null
              ? 'Score ${trust.score} of 100.'
              : 'Score ${trust.score} of 100. ${trust.nextGrade} at ${trust.nextGradeAt}.',
          child: SizedBox(
            height: 12,
            child: LayoutBuilder(
              builder: (context, c) => Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: PoolrColors.line,
                      borderRadius: BorderRadius.circular(PoolrRadius.pill),
                    ),
                  ),
                  Container(
                    width: c.maxWidth * trust.score / 100,
                    decoration: BoxDecoration(
                      color: PoolrColors.blue,
                      borderRadius: BorderRadius.circular(PoolrRadius.pill),
                    ),
                  ),
                  if (trust.nextGradeAt case final at?)
                    Positioned(
                      left: c.maxWidth * at / 100,
                      top: -6,
                      child: Container(width: 2, height: 24, color: PoolrColors.green),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Now ${trust.score}', style: PoolrType.small.copyWith(height: _lh)),
            if (trust.nextGrade != null)
              Text(
                '${trust.nextGrade} at ${trust.nextGradeAt}',
                style: PoolrType.small.copyWith(height: _lh, color: PoolrColors.green, fontWeight: FontWeight.w700),
              ),
          ],
        ),
      ],
    );

    final advice = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: PoolrColors.lightBlue, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${trust.pointsToNext} points to ${trust.nextGrade}',
            style: PoolrType.strong.copyWith(fontSize: 15, height: _lh),
          ),
          if (trust.biggestWin case final win?) ...[
            const SizedBox(height: 6),
            Text(win, style: PoolrType.bodySm.copyWith(color: PoolrColors.ink, height: 1.5)),
          ],
          if (trust.nextGradePerks case final perks?) ...[
            const SizedBox(height: 10),
            Text(
              perks,
              style: PoolrType.strong.copyWith(fontSize: 13, height: _lh, color: PoolrColors.blue),
            ),
          ],
        ],
      ),
    );

    // At the top grade there is no next grade to work towards.
    if (trust.nextGrade == null) return PortalCard(child: meter);

    return PortalCard(
      child: LayoutBuilder(
        builder: (context, c) {
          if (c.maxWidth < 320 + 352 + 24) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [meter, const SizedBox(height: 24), advice],
            );
          }
          // CSS flex 1 1 320px each; the advice panel's 16 padding adds 32
          // to its basis, so it ends up 32 wider.
          final half = (c.maxWidth - 24 - 32) / 2;
          return Row(
            children: [
              SizedBox(width: half, child: meter),
              const SizedBox(width: 24),
              SizedBox(width: half + 32, child: advice),
            ],
          );
        },
      ),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.stats});

  final List<DashStat> stats;

  @override
  Widget build(BuildContext context) {
    return _AutoGrid(
      minWidth: 200,
      children: [
        for (final s in stats)
          PortalCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.label, style: PortalType.kicker.copyWith(height: _lh)),
                const SizedBox(height: 4),
                Text(s.value, style: _big),
                Text(
                  s.note,
                  style: PoolrType.caption.copyWith(
                    height: _lh,
                    color: _toneColor(s.noteTone),
                    fontWeight: s.noteTone == DashTone.slate ? FontWeight.w400 : FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Status pill as the board draws it (3/8 padding, 12 bold).
class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.tone});

  final String label;
  final DashTone tone;

  @override
  Widget build(BuildContext context) {
    final bg = switch (tone) {
      DashTone.blue => PoolrColors.lightBlue,
      DashTone.green => PoolrColors.greenTint,
      DashTone.amber => PoolrColors.amberTint,
      DashTone.slate => PoolrColors.mist,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(PoolrRadius.pill)),
      child: Text(
        label,
        style: PoolrType.strong.copyWith(fontSize: 12, height: _lh, color: _toneColor(tone)),
      ),
    );
  }
}

class _PoolsCard extends StatelessWidget {
  const _PoolsCard({required this.count, required this.pools});

  final int count;
  final List<PoolNeed> pools;

  // Column shares measured from the board's auto table layout.
  static const _widths = {
    0: FlexColumnWidth(188),
    1: FlexColumnWidth(91),
    2: FlexColumnWidth(183),
    3: FlexColumnWidth(215),
  };

  @override
  Widget build(BuildContext context) {
    final td = PoolrType.bodySm.copyWith(height: _lh);
    Widget th(String t) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Semantics(
        header: true,
        child: Text(t, style: PortalType.th.copyWith(height: _lh)),
      ),
    );
    Widget cell(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      child: Align(alignment: Alignment.centerLeft, child: child),
    );

    final table = Table(
      columnWidths: _widths,
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: PoolrColors.line)),
          ),
          children: [th('Pool'), th('Members'), th('Status'), th('What to do')],
        ),
        for (final p in pools)
          TableRow(
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: PoolrColors.divider)),
            ),
            children: [
              cell(Text(p.name, style: td.copyWith(fontWeight: FontWeight.w700))),
              cell(Text('${p.seatsNow} of ${p.seats}', style: td)),
              // In the browser the pill's own padding does not make the row taller.
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12 - 1.7),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _Pill(label: p.status, tone: p.statusTone),
                ),
              ),
              cell(
                p.actionRoute == null
                    ? Text(p.action, style: td)
                    : _Link(label: p.action, onPressed: () => context.go(p.actionRoute!)),
              ),
            ],
          ),
      ],
    );

    return PortalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Semantics(header: true, child: Text('Pools that need you', style: _h2)),
              ),
              _Link(label: 'All $count pools', onPressed: () => context.go(Routes.pools)),
            ],
          ),
          const SizedBox(height: 10),
          if (pools.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'No pools need you right now.',
                style: PoolrType.bodySm.copyWith(height: _lh, color: PoolrColors.slate),
              ),
            )
          // A phone scrolls the table sideways (the board's overflow-x: auto).
          else if (isPhone(context))
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(width: 600, child: table),
            )
          else
            table,
        ],
      ),
    );
  }
}

class _PayoutsCard extends StatelessWidget {
  const _PayoutsCard({required this.payouts});

  final List<UpcomingPayout> payouts;

  @override
  Widget build(BuildContext context) {
    final date = DateFormat('EEE d MMMM');
    return PortalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text('Next payouts', style: _h2)),
          const SizedBox(height: 6),
          if (payouts.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'No payouts scheduled yet.',
                style: PoolrType.bodySm.copyWith(height: _lh, color: PoolrColors.slate),
              ),
            ),
          for (final p in payouts)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: PoolrColors.divider)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(date.format(p.scheduledFor), style: PoolrType.bodySm.copyWith(height: _lh)),
                  Text(
                    moneyExact(p.amountMinor, currency: p.currency),
                    style: PoolrType.bodySm.copyWith(height: _lh, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: _Link(label: 'See payouts and holds', onPressed: () => context.go(Routes.payouts)),
          ),
        ],
      ),
    );
  }
}

class _QuotesCard extends StatelessWidget {
  const _QuotesCard({required this.quotes});

  final List<MemberQuote> quotes;

  @override
  Widget build(BuildContext context) {
    return PortalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text('What members said this month', style: _h2)),
          const SizedBox(height: 12),
          _AutoGrid(
            minWidth: 260,
            children: [
              for (final q in quotes)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: q.happy ? PoolrColors.greenTint : PoolrColors.amberSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Member-written text: plain Text only.
                      Text(
                        '"${q.text}"',
                        style: PoolrType.bodySm.copyWith(
                          color: q.happy ? _greenInk : PoolrColors.amberInk,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        q.who,
                        style: PoolrType.small.copyWith(color: q.happy ? _greenInk : PoolrColors.amberInk, height: 1.5),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Dark green text on the green quote panels (board #0B4D2B, no token).
const _greenInk = Color(0xFF0B4D2B);
