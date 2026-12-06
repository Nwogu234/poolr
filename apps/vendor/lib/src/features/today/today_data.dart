import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../common/portal_widgets.dart';
import '../../providers.dart';
import '../../routes.dart';
import '../dashboard/dashboard_repository.dart';

/// How urgent a task on Today is; picks the dot colour.
enum TodayTaskTone { question, setup, dispute }

/// One thing the vendor should do today (board M2).
class TodayTask {
  const TodayTask({required this.title, required this.detail, required this.tone, required this.route});

  /// Bold first line ("Reply to Glow Studio").
  final String title;

  /// Grey second line ("asked 9 hrs ago").
  final String detail;
  final TodayTaskTone tone;

  /// Page the row opens.
  final String route;
}

/// The vendor's Stamp of Trust as the inspections publish it.
class TodayTrust {
  const TodayTrust({required this.score, required this.grade, required this.tip});

  final int score;
  final String grade;

  /// Null at the top grade when there is no advice.
  final String? tip;
}

/// Everything on the Today tab.
class TodayData {
  const TodayData({
    required this.tasks,
    required this.trust,
    required this.showPayout,
    required this.nextPayoutAmountMinor,
    required this.nextPayoutScheduledFor,
    required this.currency,
    required this.businessCount,
    required this.poolCount,
  });

  final List<TodayTask> tasks;
  final TodayTrust trust;

  /// False for the support role: the Next payout figure is hidden.
  final bool showPayout;

  /// Null when nothing is scheduled.
  final int? nextPayoutAmountMinor;
  final DateTime? nextPayoutScheduledFor;
  final String currency;
  final int businessCount;
  final int poolCount;
}

/// Board M2 from `vendor_dashboard` (the same read as the Dashboard).
final todayDataProvider = FutureProvider<TodayData>((ref) async {
  final d = await ref.watch(vendorDashboardProvider.future);
  return todayFromContract(
    d,
    now: ref.watch(clockProvider)(),
    canSeeMoney: ref.watch(canSeeMoneyProvider),
    currency: ref.watch(vendorIdentityProvider).currency,
  );
});

/// Maps `vendor_dashboard` onto board M2.
TodayData todayFromContract(
  VendorDashboard d, {
  required DateTime now,
  required bool canSeeMoney,
  String currency = 'GBP',
}) {
  final next = d.nextGrade;
  final payout = canSeeMoney && d.nextPayouts.isNotEmpty ? d.nextPayouts.first : null;
  return TodayData(
    tasks: [for (final t in d.todos) ?todayTask(t, d, now: now, currency: payout?.currency ?? currency)],
    trust: TodayTrust(
      score: d.score ?? 0,
      grade: gradeLabel(d.grade),
      tip: next == null ? null : (next.tip ?? '${next.pointsNeeded ?? 0} points to ${gradeLabel(next.grade)}.'),
    ),
    showPayout: canSeeMoney,
    nextPayoutAmountMinor: payout?.amountMinor,
    nextPayoutScheduledFor: payout?.scheduledFor,
    currency: payout?.currency ?? currency,
    // TODO(contract): vendor_dashboard has no business or pool totals; sample values kept.
    businessCount: 38,
    poolCount: 9,
  );
}

/// One todo as a Today row; null for a kind this app doesn't know.
TodayTask? todayTask(DashboardTodo t, VendorDashboard d, {required DateTime now, String currency = 'GBP'}) {
  final due = t.dueAt == null ? null : DateFormat('EEE d MMM').format(t.dueAt!);
  switch (t.kind) {
    case 'reply':
      final poolId = t.poolId;
      if (poolId == null) return null;
      // The todo has no question time; the pool row has the oldest unanswered one.
      final askedAt = d.poolsNeedingYou.where((p) => p.poolId == poolId).firstOrNull?.askedAt;
      return TodayTask(
        title: t.title,
        detail: askedAt != null ? 'asked ${agoLabel(now.difference(askedAt))}' : (due == null ? '' : 'reply by $due'),
        tone: TodayTaskTone.question,
        route: Routes.pool(poolId),
      );
    case 'confirm_setup':
      return TodayTask(
        title: 'Mark setup done',
        // Support gets no amount: show what to set up instead of £0.
        detail: t.amountMinor == null ? t.title : 'Releases ${money(t.amountMinor!, currency: currency)}',
        tone: TodayTaskTone.setup,
        route: Routes.payouts,
      );
    case 'dispute':
      return TodayTask(
        title: 'Answer a dispute',
        detail: due == null ? t.title : '${t.title} · by $due',
        tone: TodayTaskTone.dispute,
        route: Routes.disputes,
      );
  }
  return null;
}
