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
import 'share_sheet.dart';

/// Board 9d. A live pool where another business has given notice: what
/// happens to the price, and how filling the seat keeps it the same.
class SeatOpenView extends ConsumerWidget {
  const SeatOpenView({super.key, required this.myPool, required this.outlook});

  final MyPool myPool;
  final PoolOutlook outlook;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final money = ref.watch(moneyFormatProvider);
    final pool = myPool.pool;
    final d = pool.deal;
    final leaver = outlook.leaver!;
    final price = money.format(outlook.priceNow);
    final term = d.term;
    String short(DateTime t) => PoolrDates.dayMonthShort(t);

    final steps = <_Step>[
      _Step(
        color: PoolrColors.green,
        title: l10n.stepNowTo(short(leaver.leavesAt)),
        value: price,
        note: l10n.stepNowToNote(leaver.businessName),
      ),
      if (outlook.protectedUntil != null)
        _Step(
          color: PoolrColors.green,
          title: l10n.stepDateRange(short(leaver.leavesAt), short(outlook.protectedUntil!)),
          value: l10n.stepProtected(price),
          note: l10n.stepProtectedNote(leaver.businessName),
        ),
      if (outlook.protectedUntil != null && outlook.guaranteeUntil != null)
        _Step(
          color: PoolrColors.blue,
          title: l10n.stepDateRange(short(outlook.protectedUntil!), short(outlook.guaranteeUntil!)),
          value: l10n.stepGuarantee(price),
          note: l10n.stepGuaranteeNote,
        ),
      if (outlook.priceAfter != null)
        _Step(
          color: PoolrColors.amber,
          title: l10n.stepFromIfEmpty(short(outlook.guaranteeUntil ?? outlook.protectedUntil ?? leaver.leavesAt)),
          value: money.format(outlook.priceAfter!),
          note: l10n.stepFromIfEmptyNote(pool.joined - 1, price),
        ),
    ];

    return Scaffold(
      backgroundColor: PoolrColors.white,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            ScreenHeader(
              titleStyle: PoolrType.strong.copyWith(fontSize: 14),
              title: l10n.poolTitle(d.vendor.name),
              backTooltip: l10n.backToMyPools,
              onBack: () => context.canPop() ? context.pop() : context.go(Routes.pools),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(price, style: PoolrType.priceLg.copyWith(fontSize: 30)),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(l10n.perMonthAllIn, style: PoolrType.caption),
                      ),
                      const Spacer(),
                      StatusPill(
                        term.isRolling ? l10n.liveRollingPill : l10n.liveFixedPill(term.months!),
                        tone: PillTone.green,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  NoticeBox(
                    tone: NoticeTone.warning,
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: l10n.seatOpenBannerLead(leaver.businessName, PoolrDates.dayMonth(leaver.leavesAt)),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          TextSpan(
                            text: outlook.guaranteeMonths > 0
                                ? l10n.seatOpenBannerBody(
                                    price,
                                    outlook.monthsHeld,
                                    leaver.businessName,
                                    outlook.guaranteeMonths,
                                  )
                                : l10n.seatOpenBannerBodyNoGuarantee(price, leaver.businessName),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Semantics(header: true, child: Text(l10n.whatHappensToPrice, style: PoolrType.section)),
                  const SizedBox(height: 12),
                  for (var i = 0; i < steps.length; i++) _Timeline(step: steps[i], last: i == steps.length - 1),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: PoolrColors.paleBlue,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: PoolrColors.blue),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l10n.fillSeatTitle, style: PoolrType.strong.copyWith(fontSize: 15)),
                        const SizedBox(height: 4),
                        Text(
                          outlook.waitingCount > 0
                              ? l10n.fillSeatBodyQueue(d.vendor.name)
                              : l10n.fillSeatBody(0, d.vendor.name),
                          style: PoolrType.bodySm.copyWith(color: PoolrColors.ink, height: 1.45),
                        ),
                        const SizedBox(height: 12),
                        PoolrButton(
                          label: l10n.shareOpenSeat,
                          height: 44,
                          onPressed: () => showShareSheet(context, myPool),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: PoolrColors.mist, borderRadius: BorderRadius.circular(14)),
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: l10n.mergingLead,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          TextSpan(text: l10n.mergingBody(d.vendor.name)),
                        ],
                      ),
                      style: PoolrType.caption.copyWith(color: PoolrColors.navy, height: 1.5),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Semantics(header: true, child: Text(l10n.whosIn, style: PoolrType.section)),
                  const SizedBox(height: 8),
                  for (final m in pool.members)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        m.isYou
                            ? l10n.memberYou(m.businessName)
                            : m.businessName == leaver.businessName
                            ? l10n.memberLeaving(m.businessName, short(leaver.leavesAt))
                            : m.businessName,
                        style: PoolrType.bodySm.copyWith(
                          height: 1.5,
                          color: m.businessName == leaver.businessName ? PoolrColors.slate : PoolrColors.navy,
                        ),
                      ),
                    ),
                  const SizedBox(height: 14),
                  if (myPool.seatStatus == SeatStatus.active)
                    InkWell(
                      onTap: () => context.push(Routes.leave(pool.id)),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          children: [
                            Expanded(child: Text(l10n.leaveThisPool, style: PoolrType.strong.copyWith(fontSize: 14))),
                            const Icon(LucideIcons.chevronRight, size: 18, color: PoolrColors.slate),
                          ],
                        ),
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

class _Step {
  const _Step({required this.color, required this.title, required this.value, required this.note});

  final Color color;
  final String title;
  final String value;
  final String note;
}

class _Timeline extends StatelessWidget {
  const _Timeline({required this.step, required this.last});

  final _Step step;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 24,
            child: Column(
              children: [
                const SizedBox(height: 3),
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(color: step.color, shape: BoxShape.circle),
                ),
                if (!last) Expanded(child: Container(width: 2, color: PoolrColors.line)),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: step.title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    TextSpan(text: ' · ${step.value}\n'),
                    TextSpan(text: step.note, style: PoolrType.caption.copyWith(height: 1.5)),
                  ],
                ),
                style: PoolrType.bodySm.copyWith(color: PoolrColors.navy, height: 1.5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
