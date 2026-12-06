import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../routes.dart';

/// Colour of a status pill or a figure's note line on the dashboard.
enum DashTone { blue, green, amber, slate }

/// The vendor's Stamp of Trust and the advice beside it.
class TrustSummary {
  const TrustSummary({
    required this.grade,
    required this.score,
    required this.nextGrade,
    required this.nextGradeAt,
    required this.biggestWin,
    required this.nextGradePerks,
  });

  /// Current grade label ("Good"), from `vendors.grade`.
  final String grade;

  /// Score out of 100, from `vendors.score`.
  final int score;
  final String nextGrade;
  final int nextGradeAt;

  /// Plain-English advice on how to reach the next grade.
  final String biggestWin;

  /// What changes at the next grade.
  final String nextGradePerks;

  int get pointsToNext => nextGradeAt - score;
}

/// One of the four figures under the Stamp of Trust.
class DashStat {
  const DashStat({required this.label, required this.value, required this.note, required this.noteTone});

  final String label;
  final String value;
  final String note;
  final DashTone noteTone;
}

/// A row in "Pools that need you".
class PoolNeed {
  const PoolNeed({
    required this.poolId,
    required this.name,
    required this.seatsNow,
    required this.seats,
    required this.status,
    required this.statusTone,
    required this.action,
    this.actionRoute,
  });

  final String poolId;
  final String name;
  final int seatsNow;
  final int seats;
  final String status;
  final DashTone statusTone;
  final String action;

  /// Where the action goes; null when there is nothing to do (plain text).
  final String? actionRoute;
}

/// A scheduled payout (`payouts.scheduled_for`, `amount_minor`, `currency`).
class UpcomingPayout {
  const UpcomingPayout({required this.scheduledFor, required this.amountMinor, required this.currency});

  final DateTime scheduledFor;
  final int amountMinor;
  final String currency;
}

/// A member review quote, green when happy and amber when not.
class MemberQuote {
  const MemberQuote({required this.text, required this.who, required this.happy});

  final String text;
  final String who;
  final bool happy;
}

class DashboardData {
  const DashboardData({
    required this.trust,
    required this.stats,
    required this.poolCount,
    required this.pools,
    required this.payouts,
    required this.quotes,
  });

  final TrustSummary trust;
  final List<DashStat> stats;

  /// Total pools, for the "All 9 pools" link.
  final int poolCount;
  final List<PoolNeed> pools;
  final List<UpcomingPayout> payouts;
  final List<MemberQuote> quotes;
}

/// Sample data from board V2. Replaced by Supabase reads later.
final dashboardDataProvider = Provider<DashboardData>(
  (ref) => DashboardData(
    trust: const TrustSummary(
      grade: 'Good',
      score: 74,
      nextGrade: 'Outstanding',
      nextGradeAt: 85,
      biggestWin:
          "Your biggest win is support. Reply to members within 4 hours, like other Good vendors do, and you'd "
          'gain about 8 points.',
      nextGradePerks: 'At Outstanding: fee drops from 10% to 7% · payouts in 2 days · top placement',
    ),
    stats: const [
      DashStat(label: 'Members who renewed', value: '90%', note: '28 of 31 · above average', noteTone: DashTone.green),
      DashStat(
        label: 'First reply to members',
        value: '22 hrs',
        note: 'Good vendors average 4 hrs',
        noteTone: DashTone.amber,
      ),
      DashStat(label: 'Delivered on time', value: '100%', note: '186 of 186 payroll runs', noteTone: DashTone.green),
      DashStat(label: 'Strikes', value: '0', note: 'Clean since March', noteTone: DashTone.slate),
    ],
    poolCount: 9,
    pools: [
      const PoolNeed(
        poolId: 'pool-3',
        name: 'Bright Dental pool',
        seatsNow: 2,
        seats: 5,
        status: 'Forming',
        statusTone: DashTone.blue,
        action: 'Nothing, starts at 3',
      ),
      PoolNeed(
        poolId: 'pool-7',
        name: 'Leeds Salons pool',
        seatsNow: 4,
        seats: 5,
        status: 'Question waiting',
        statusTone: DashTone.amber,
        action: 'Reply (asked 9 hrs ago)',
        actionRoute: Routes.pool('pool-7'),
      ),
      const PoolNeed(
        poolId: 'pool-5',
        name: 'Harrogate Vets pool',
        seatsNow: 5,
        seats: 5,
        status: 'Renewing in 14 days',
        statusTone: DashTone.green,
        action: 'Send a thank-you',
        actionRoute: Routes.pools,
      ),
    ],
    payouts: [
      // The boards print "Tue 9 / Tue 16 December", which are Tuesdays in 2025 (payout day is Tuesday).
      // Kept as drawn, like the Payouts page; live data supplies real dates.
      UpcomingPayout(scheduledFor: DateTime(2025, 12, 9), amountMinor: 102600, currency: 'GBP'),
      UpcomingPayout(scheduledFor: DateTime(2025, 12, 16), amountMinor: 68400, currency: 'GBP'),
    ],
    quotes: const [
      MemberQuote(
        text: 'Payroll just happens now. Saved me a whole afternoon a month.',
        who: 'Hair salon, Leeds',
        happy: true,
      ),
      MemberQuote(
        text: 'Pension setup was painless. Clear and honest pricing.',
        who: 'Vet practice, Harrogate',
        happy: true,
      ),
      MemberQuote(text: 'Took two days to hear back at month end.', who: 'Dental practice, Leeds', happy: false),
    ],
  ),
);
