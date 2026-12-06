import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../routes.dart';

/// How urgent a task on Today is; picks the dot colour.
enum TodayTaskTone { question, setup, dispute }

/// One thing the vendor should do today (board M2).
class TodayTask {
  const TodayTask({required this.title, required this.detail, required this.tone, required this.route});

  /// Bold first line ("Reply to Glow Studio").
  final String title;

  /// Grey second line ("Pool 7 · asked 9 hrs ago").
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
  final String tip;
}

/// Everything on the Today tab.
class TodayData {
  const TodayData({
    required this.poolId,
    required this.questionBusiness,
    required this.questionAskedAt,
    required this.setupReleaseMinor,
    required this.disputeBusiness,
    required this.disputeVendorReplyDue,
    required this.disputeVendorReplyDueLabel,
    required this.trust,
    required this.nextPayoutAmountMinor,
    required this.nextPayoutScheduledFor,
    required this.nextPayoutLabel,
    required this.currency,
    required this.businessCount,
    required this.poolCount,
  });

  final String poolId;
  final String questionBusiness;
  final DateTime questionAskedAt;

  /// Money released when the vendor marks setup done.
  final int setupReleaseMinor;
  final String disputeBusiness;
  final DateTime disputeVendorReplyDue;

  /// Deadline as the board writes it. Kept as text because board M2 says
  /// "Wed 10 Dec", while 10 December 2026 is a Thursday.
  final String disputeVendorReplyDueLabel;
  final TodayTrust trust;
  final int nextPayoutAmountMinor;
  final DateTime nextPayoutScheduledFor;

  /// Payout day as the board writes it ("Tue 9 Dec"; 9 December 2026 is a
  /// Wednesday, so this is board copy rather than a formatted date).
  final String nextPayoutLabel;
  final String currency;
  final int businessCount;
  final int poolCount;

  /// Pool number shown to the vendor ("Pool 7" for pool-7).
  String get poolLabel => 'Pool ${poolId.replaceFirst('pool-', '')}';

  String get poolRoute => Routes.pool(poolId);
}

/// Sample data from board M2 (Saturday 5 December 2026, 7pm).
final todayDataProvider = Provider<TodayData>(
  (ref) => TodayData(
    poolId: 'pool-7',
    questionBusiness: 'Glow Studio',
    questionAskedAt: DateTime(2026, 12, 5, 10),
    setupReleaseMinor: 12240,
    disputeBusiness: 'Bean There',
    disputeVendorReplyDue: DateTime(2026, 12, 10, 17),
    disputeVendorReplyDueLabel: 'Wed 10 Dec',
    trust: const TodayTrust(score: 74, grade: 'Good', tip: 'Reply within 4 hours to close the gap to Outstanding.'),
    nextPayoutAmountMinor: 102600,
    nextPayoutScheduledFor: DateTime(2026, 12, 9),
    nextPayoutLabel: 'Tue 9 Dec',
    currency: 'GBP',
    businessCount: 38,
    poolCount: 9,
  ),
);
