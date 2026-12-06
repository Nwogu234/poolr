import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../providers.dart';
import '../../routes.dart';
import 'dashboard_repository.dart';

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

  /// Null at the top grade (no marker, no advice panel).
  final String? nextGrade;
  final int? nextGradeAt;

  /// Plain-English advice on how to reach the next grade.
  final String? biggestWin;

  /// What changes at the next grade.
  final String? nextGradePerks;

  int get pointsToNext => (nextGradeAt ?? score) - score;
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

  /// Null for the support role: the payouts card is hidden.
  final List<UpcomingPayout>? payouts;

  /// Empty hides the card.
  final List<MemberQuote> quotes;
}

/// Board V2 from `vendor_dashboard`.
final dashboardDataProvider = FutureProvider<DashboardData>((ref) async {
  final d = await ref.watch(vendorDashboardProvider.future);
  return dashboardFromContract(d, now: ref.watch(clockProvider)(), canSeeMoney: ref.watch(canSeeMoneyProvider));
});

/// Maps `vendor_dashboard` onto board V2's view models.
DashboardData dashboardFromContract(VendorDashboard d, {required DateTime now, required bool canSeeMoney}) {
  final next = d.nextGrade;
  final nextLabel = next == null ? null : gradeLabel(next.grade);
  return DashboardData(
    trust: TrustSummary(
      grade: gradeLabel(d.grade),
      score: d.score ?? 0,
      nextGrade: nextLabel,
      nextGradeAt: next?.atScore,
      biggestWin: next?.tip,
      nextGradePerks: (next == null || next.perks.isEmpty) ? null : 'At $nextLabel: ${next.perks.join(' · ')}',
    ),
    stats: [_renewals(d.renewals), _firstReply(d.firstReplyHours), _onTime(d.onTime), _strikes(d.strikes, now)],
    // TODO(contract): vendor_dashboard has no total pool count; sample value kept.
    poolCount: 9,
    pools: [for (final p in d.poolsNeedingYou) ?_poolNeed(p, now)],
    payouts: canSeeMoney
        ? [
            for (final p in d.nextPayouts)
              UpcomingPayout(scheduledFor: p.scheduledFor, amountMinor: p.amountMinor, currency: p.currency),
          ]
        : null,
    quotes: [for (final q in d.memberQuotes) MemberQuote(text: q.text, who: quoteWho(q), happy: q.tone == 'good')],
  );
}

/// "Hair salon, Leeds", or the business type alone when the town is null.
String quoteWho(QuoteRow q) {
  final type = q.businessType?.trim() ?? '';
  final town = q.town?.trim() ?? '';
  if (town.isEmpty) return type;
  if (type.isEmpty) return town;
  return '$type, $town';
}

const _dash = '\u2013';

DashStat _renewals(Renewals r) {
  const label = 'Members who renewed';
  if (r.pct == null) {
    return const DashStat(label: label, value: _dash, note: 'Not enough members yet', noteTone: DashTone.slate);
  }
  final counts = (r.renewed != null && r.total != null) ? '${r.renewed} of ${r.total}' : null;
  final platform = r.platformPct;
  final (compare, tone) = platform == null
      ? (null, DashTone.slate)
      : r.pct!.round() > platform.round()
      ? ('above average', DashTone.green)
      : r.pct!.round() < platform.round()
      ? ('below average', DashTone.amber)
      : ('about average', DashTone.slate);
  return DashStat(label: label, value: '${r.pct!.round()}%', note: [?counts, ?compare].join(' · '), noteTone: tone);
}

DashStat _firstReply(num? hours) {
  final h = hours?.round();
  return DashStat(
    label: 'First reply to members',
    value: h == null ? _dash : '$h ${h == 1 ? 'hr' : 'hrs'}',
    // TODO(contract): first_reply_hours has no grade average; the board's comparison is kept as sample text.
    note: 'Good vendors average 4 hrs',
    noteTone: DashTone.amber,
  );
}

DashStat _onTime(OnTime o) {
  const label = 'Delivered on time';
  if (o.total <= 0) {
    return const DashStat(label: label, value: _dash, note: 'None due yet', noteTone: DashTone.slate);
  }
  return DashStat(
    label: label,
    value: '${(100 * o.delivered / o.total).round()}%',
    note: '${o.delivered} of ${o.total} ${o.unitLabel}'.trim(),
    noteTone: o.delivered >= o.total ? DashTone.green : DashTone.amber,
  );
}

DashStat _strikes(Strikes s, DateTime now) {
  final since = s.cleanSince;
  final month = since == null ? null : DateFormat(since.year == now.year ? 'MMMM' : 'MMMM y').format(since);
  return DashStat(
    label: 'Strikes',
    value: '${s.count}',
    note: month == null ? '' : (s.count == 0 ? 'Clean since $month' : 'Last strike in $month'),
    noteTone: s.count == 0 ? DashTone.slate : DashTone.amber,
  );
}

PoolNeed? _poolNeed(PoolNeedingYou p, DateTime now) {
  switch (p.status) {
    case 'forming':
      return PoolNeed(
        poolId: p.poolId,
        name: p.label,
        seatsNow: p.seatsNow,
        seats: p.maxSeats,
        status: 'Forming',
        statusTone: DashTone.blue,
        action: p.startAt == null ? 'Nothing for now' : 'Nothing, starts at ${p.startAt}',
      );
    case 'question_waiting':
      return PoolNeed(
        poolId: p.poolId,
        name: p.label,
        seatsNow: p.seatsNow,
        seats: p.maxSeats,
        status: 'Question waiting',
        statusTone: DashTone.amber,
        action: p.askedAt == null ? 'Reply' : 'Reply (asked ${agoLabel(now.difference(p.askedAt!))})',
        actionRoute: Routes.pool(p.poolId),
      );
    case 'renewing':
      final renews = p.renewsAt;
      final days = renews == null ? null : _dateOnly(renews).difference(_dateOnly(now)).inDays;
      return PoolNeed(
        poolId: p.poolId,
        name: p.label,
        seatsNow: p.seatsNow,
        seats: p.maxSeats,
        status: switch (days) {
          null => 'Renewing',
          <= 0 => 'Renewing today',
          1 => 'Renewing in 1 day',
          final n => 'Renewing in $n days',
        },
        statusTone: DashTone.green,
        action: 'Send a thank-you',
        actionRoute: Routes.pools,
      );
  }
  return null;
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
