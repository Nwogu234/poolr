import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/async_page.dart';
import '../../common/portal_widgets.dart';
import '../../providers.dart';
import '../dashboard/dashboard_repository.dart';
import 'today_data.dart';

/// Board M2. Today: the phone home tab with the day's tasks, the Stamp of
/// Trust and two key figures.
class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(vendorIdentityProvider);
    final now = ref.watch(clockProvider)();
    return AsyncPage(
      value: ref.watch(todayDataProvider),
      onRetry: () => ref.invalidate(vendorDashboardProvider),
      data: (data) {
        final tasks = data.tasks;
        return PortalPage(
          children: [
            Text('${me.shortName} · ${DateFormat('EEEE').format(now)}', style: PortalType.kicker),
            Semantics(
              header: true,
              child: Text(switch (tasks.length) {
                0 => 'Nothing to do today',
                1 => '1 thing today',
                final n => '$n things today',
              }, style: PoolrType.title.copyWith(fontSize: 26, letterSpacing: 0, height: 1.1)),
            ),
            const SizedBox(height: 14),
            for (final (i, t) in tasks.indexed) ...[if (i > 0) const SizedBox(height: 10), _TaskRow(task: t)],
            const SizedBox(height: 18),
            _TrustCard(trust: data.trust),
            const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Support role: no money figures, so no Next payout.
                  if (data.showPayout) ...[
                    Expanded(
                      child: _Figure(
                        label: 'Next payout',
                        value: data.nextPayoutAmountMinor == null
                            ? '\u2013'
                            : money(data.nextPayoutAmountMinor!, currency: data.currency),
                        note: data.nextPayoutScheduledFor == null
                            ? 'Nothing scheduled'
                            : DateFormat('EEE d MMM').format(data.nextPayoutScheduledFor!),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: _Figure(
                      label: 'Businesses',
                      value: '${data.businessCount}',
                      note: 'in ${data.poolCount} pools',
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.task});

  final TodayTask task;

  Color get _dot => switch (task.tone) {
    TodayTaskTone.question => PoolrColors.amber,
    TodayTaskTone.setup => PoolrColors.blue,
    TodayTaskTone.dispute => PoolrColors.red,
  };

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: PoolrColors.line),
    );
    return Semantics(
      link: true,
      child: Material(
        color: PoolrColors.white,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: () => context.go(task.route),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(color: _dot, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(task.title, style: PoolrType.bodyMd.copyWith(fontWeight: FontWeight.w700, height: 1.35)),
                        Text(task.detail, style: PoolrType.caption.copyWith(height: 1.7)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  ExcludeSemantics(
                    child: Text('›', style: PoolrType.bodyLg.copyWith(color: PoolrColors.slate)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TrustCard extends StatelessWidget {
  const _TrustCard({required this.trust});

  final TodayTrust trust;

  @override
  Widget build(BuildContext context) {
    final muted = PoolrType.caption.copyWith(color: PoolrColors.onNavyMuted);
    final big = PoolrType.title.copyWith(
      fontSize: 28,
      fontWeight: FontWeight.w700,
      letterSpacing: 0,
      height: 1.1,
      color: PoolrColors.white,
    );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: PoolrColors.navy, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text('Stamp of Trust', style: muted)),
          Text.rich(
            TextSpan(
              text: '${trust.score}',
              children: [
                TextSpan(
                  text: ' / 100 · ${trust.grade}',
                  style: big.copyWith(fontSize: 15, color: PoolrColors.onNavyMuted),
                ),
              ],
            ),
            style: big,
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: SizedBox(
              height: 8,
              child: Stack(
                children: [
                  const Positioned.fill(child: ColoredBox(color: PoolrColors.ink)),
                  FractionallySizedBox(
                    widthFactor: trust.score.clamp(0, 100) / 100,
                    child: DecoratedBox(
                      decoration: BoxDecoration(color: PoolrColors.avatarBlue, borderRadius: BorderRadius.circular(9)),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (trust.tip case final tip?) ...[const SizedBox(height: 8), Text(tip, style: muted.copyWith(height: 1.35))],
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value, required this.note});

  final String label;
  final String value;
  final String note;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: PoolrColors.mist, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: PoolrType.small),
          Text(value, style: PoolrType.bodyLg.copyWith(fontSize: 18, fontWeight: FontWeight.w700, height: 1.3)),
          Text(note, style: PoolrType.small),
        ],
      ),
    );
  }
}
