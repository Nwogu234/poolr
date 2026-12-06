import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/async_page.dart';
import '../../l10n.dart';
import '../../routes.dart';
import 'standing_providers.dart';

/// Board "Your standing". The member's badge, progress to the next level,
/// what it's based on and the levels.
class StandingScreen extends ConsumerWidget {
  const StandingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncPage<MemberStanding>(
      value: ref.watch(myStandingProvider),
      builder: (s) => _StandingBody(standing: s),
    );
  }
}

class _StandingBody extends StatelessWidget {
  const _StandingBody({required this.standing});

  final MemberStanding standing;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = standing;
    final h2 = PoolrType.cardTitle.copyWith(fontSize: 18);

    final level = switch (s.level) {
      Standing.member => l10n.standingLevelMember,
      Standing.trusted => l10n.standingLevelTrusted,
      Standing.longStanding => l10n.standingLevelLongStanding,
    };
    final toNext = switch (s.nextLevel) {
      Standing.trusted => l10n.standingToTrusted(s.monthsToNext),
      Standing.longStanding => l10n.standingToLongStanding(s.monthsToNext),
      _ => null,
    };
    final problems = s.problemsRaised == 0
        ? l10n.standingNone
        : s.problemsUpheld == s.problemsRaised
        ? l10n.standingProblemsAllUpheld(s.problemsRaised)
        : l10n.standingProblemsSomeUpheld(s.problemsRaised, s.problemsUpheld);

    final rows = [
      (
        l10n.standingPaymentsOnTime,
        l10n.standingOf(s.paymentsOnTime, s.paymentsDue),
        s.paymentsOnTime == s.paymentsDue,
      ),
      (l10n.standingPoolsCompleted, '${s.poolsCompletedOrIn}', true),
      (
        l10n.standingLeftWithReplacement,
        s.poolsLeft == 0 ? l10n.standingNone : l10n.standingOf(s.leftWithReplacement, s.poolsLeft),
        true,
      ),
      (l10n.standingProblemsRaised, problems, true),
      (
        l10n.standingLostChargebacks,
        s.lostChargebacks == 0 ? l10n.standingNone : '${s.lostChargebacks}',
        s.lostChargebacks == 0,
      ),
    ];

    final levels = [
      (l10n.standingLevelMember, l10n.standingLevelMemberRule),
      (l10n.badgeTrusted, l10n.standingLevelTrustedRule),
      (l10n.badgeLongStanding, l10n.standingLevelLongStandingRule),
    ];

    return Scaffold(
      backgroundColor: PoolrColors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            ScreenHeader(
              titleStyle: PoolrType.strong.copyWith(fontSize: 14),
              title: l10n.standingTitle,
              backTooltip: l10n.back,
              onBack: () => context.canPop() ? context.pop() : context.go(Routes.account),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(color: PoolrColors.lightBlue, borderRadius: BorderRadius.circular(18)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.businessName,
                          style: PoolrType.caption.copyWith(color: PoolrColors.blue, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(level, style: PoolrType.title.copyWith(letterSpacing: 0)),
                        const SizedBox(height: 4),
                        Text(
                          l10n.standingBadgeNote,
                          style: PoolrType.bodySm.copyWith(color: PoolrColors.ink, height: 1.45),
                        ),
                        if (toNext != null && s.detailsKnown) ...[
                          const SizedBox(height: 12),
                          _ProgressBar(value: s.progress),
                          const SizedBox(height: 6),
                          Text(
                            toNext,
                            style: PoolrType.caption.copyWith(color: PoolrColors.blue, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ],
                    ),
                  ),
                  // Only the level is known: hide the counts rather than show zeros.
                  if (s.detailsKnown) ...[
                    const SizedBox(height: 20),
                    Semantics(header: true, child: Text(l10n.standingBasedOn, style: h2)),
                    const SizedBox(height: 4),
                  ],
                  for (final (label, value, good) in s.detailsKnown ? rows : const <(String, String, bool)>[])
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: const BoxDecoration(
                        border: Border(top: BorderSide(color: PoolrColors.divider)),
                      ),
                      child: Row(
                        children: [
                          Expanded(child: Text(label, style: PoolrType.bodySm.copyWith(height: 1.3))),
                          Text(
                            value,
                            style: PoolrType.bodySm.copyWith(
                              height: 1.3,
                              fontWeight: FontWeight.w700,
                              color: good ? PoolrColors.green : PoolrColors.red,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 20),
                  Semantics(header: true, child: Text(l10n.standingLevels, style: h2)),
                  const SizedBox(height: 6),
                  for (final (name, rule) in levels)
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          TextSpan(text: rule),
                        ],
                      ),
                      style: PoolrType.bodySm.copyWith(height: 1.9),
                    ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(color: PoolrColors.mist, borderRadius: BorderRadius.circular(12)),
                    child: Text(
                      l10n.standingDropsNote,
                      style: PoolrType.caption.copyWith(color: PoolrColors.ink, height: 1.5),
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

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      value: '${(value * 100).round()}%',
      child: Container(
        height: 8,
        decoration: BoxDecoration(color: PoolrColors.white, borderRadius: BorderRadius.circular(9)),
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: value,
          heightFactor: 1,
          child: Container(
            decoration: BoxDecoration(color: PoolrColors.blue, borderRadius: BorderRadius.circular(9)),
          ),
        ),
      ),
    );
  }
}
