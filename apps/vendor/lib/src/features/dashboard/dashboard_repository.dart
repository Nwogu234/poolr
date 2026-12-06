import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import '../../data/backend.dart';

/// `vendor_dashboard(p_vendor_id)` as the backend sends it. Read by board
/// V2 (Dashboard) and board M2 (Today). Figures cover the last 90 days.
class VendorDashboard {
  const VendorDashboard({
    required this.grade,
    required this.score,
    required this.nextGrade,
    required this.renewals,
    required this.firstReplyHours,
    required this.onTime,
    required this.strikes,
    required this.poolsNeedingYou,
    required this.nextPayouts,
    required this.todos,
    required this.memberQuotes,
  });

  factory VendorDashboard.fromJson(Map<String, dynamic> j) {
    final next = _map(j['next_grade']);
    final renewals = _map(j['renewals']) ?? const {};
    final onTime = _map(j['on_time']) ?? const {};
    final strikes = _map(j['strikes']) ?? const {};
    return VendorDashboard(
      grade: j['grade'] as String?,
      score: _int(j['score']),
      nextGrade: next == null ? null : NextGrade.fromJson(next),
      renewals: Renewals(
        renewed: _int(renewals['renewed']),
        total: _int(renewals['total']),
        pct: _num(renewals['pct']),
        platformPct: _num(renewals['platform_pct']),
      ),
      firstReplyHours: _num((_map(j['first_reply_hours']) ?? const {})['value']),
      onTime: OnTime(
        delivered: _int(onTime['delivered']) ?? 0,
        total: _int(onTime['total']) ?? 0,
        unitLabel: (onTime['unit_label'] as String?) ?? '',
      ),
      strikes: Strikes(count: _int(strikes['count']) ?? 0, cleanSince: _date(strikes['clean_since'])),
      poolsNeedingYou: [for (final p in _maps(j['pools_needing_you'])) PoolNeedingYou.fromJson(p)],
      nextPayouts: [
        for (final p in _maps(j['next_payouts']))
          // Owner and finance only: support gets an empty list, and a null
          // amount is never shown as £0.
          if (_int(p['amount_minor']) != null && _date(p['scheduled_for']) != null)
            NextPayout(
              scheduledFor: _date(p['scheduled_for'])!,
              amountMinor: _int(p['amount_minor'])!,
              currency: (p['currency'] as String?) ?? 'GBP',
            ),
      ],
      todos: [for (final t in _maps(j['todos'])) DashboardTodo.fromJson(t)],
      memberQuotes: [
        for (final q in _maps(j['member_quotes']))
          if ((q['text'] as String?)?.trim().isNotEmpty ?? false)
            QuoteRow(
              text: q['text'] as String,
              businessType: q['business_type'] as String?,
              town: q['town'] as String?,
              tone: (q['tone'] as String?) ?? 'good',
            ),
      ],
    );
  }

  /// good, outstanding, requires_improvement; null before the first inspection.
  final String? grade;
  final int? score;

  /// Null at the top grade.
  final NextGrade? nextGrade;
  final Renewals renewals;
  final num? firstReplyHours;
  final OnTime onTime;
  final Strikes strikes;
  final List<PoolNeedingYou> poolsNeedingYou;
  final List<NextPayout> nextPayouts;
  final List<DashboardTodo> todos;
  final List<QuoteRow> memberQuotes;
}

class NextGrade {
  const NextGrade({
    required this.grade,
    required this.atScore,
    required this.pointsNeeded,
    required this.tip,
    required this.perks,
  });

  factory NextGrade.fromJson(Map<String, dynamic> j) => NextGrade(
    grade: (j['grade'] as String?) ?? '',
    atScore: _int(j['at_score']) ?? 0,
    pointsNeeded: _int(j['points_needed']),
    tip: j['tip'] as String?,
    perks: [for (final p in (j['perks'] as List?) ?? const []) '$p'],
  );

  final String grade;
  final int atScore;
  final int? pointsNeeded;
  final String? tip;
  final List<String> perks;
}

class Renewals {
  const Renewals({required this.renewed, required this.total, required this.pct, required this.platformPct});

  final int? renewed;
  final int? total;
  final num? pct;
  final num? platformPct;
}

class OnTime {
  const OnTime({required this.delivered, required this.total, required this.unitLabel});

  final int delivered;
  final int total;
  final String unitLabel;
}

class Strikes {
  const Strikes({required this.count, required this.cleanSince});

  final int count;
  final DateTime? cleanSince;
}

class PoolNeedingYou {
  const PoolNeedingYou({
    required this.poolId,
    required this.label,
    required this.seatsNow,
    required this.maxSeats,
    required this.startAt,
    required this.status,
    required this.askedAt,
    required this.renewsAt,
  });

  factory PoolNeedingYou.fromJson(Map<String, dynamic> j) => PoolNeedingYou(
    poolId: j['pool_id'] as String,
    label: (j['label'] as String?) ?? '',
    seatsNow: _int(j['seats_now']) ?? 0,
    maxSeats: _int(j['max_seats']) ?? 5,
    startAt: _int(j['start_at']),
    status: (j['status'] as String?) ?? '',
    askedAt: _date(j['asked_at']),
    renewsAt: _date(j['renews_at']),
  );

  final String poolId;
  final String label;
  final int seatsNow;
  final int maxSeats;
  final int? startAt;

  /// forming, question_waiting or renewing.
  final String status;
  final DateTime? askedAt;
  final DateTime? renewsAt;
}

class NextPayout {
  const NextPayout({required this.scheduledFor, required this.amountMinor, required this.currency});

  final DateTime scheduledFor;
  final int amountMinor;
  final String currency;
}

/// One thing to do: reply, confirm_setup or dispute.
class DashboardTodo {
  const DashboardTodo({
    required this.kind,
    required this.poolId,
    required this.title,
    required this.dueAt,
    this.commentId,
    this.seatId,
    this.disputeId,
    this.amountMinor,
  });

  factory DashboardTodo.fromJson(Map<String, dynamic> j) => DashboardTodo(
    kind: (j['kind'] as String?) ?? '',
    poolId: j['pool_id'] as String?,
    commentId: j['comment_id'] as String?,
    seatId: j['seat_id'] as String?,
    disputeId: j['dispute_id'] as String?,
    title: (j['title'] as String?) ?? '',
    dueAt: _date(j['due_at']),
    amountMinor: _int(j['amount_minor']),
  );

  final String kind;
  final String? poolId;
  final String? commentId;
  final String? seatId;
  final String? disputeId;
  final String title;
  final DateTime? dueAt;

  /// Owner and finance only; null for support.
  final int? amountMinor;
}

/// A member's comment they chose to show. No names, ids or dates.
class QuoteRow {
  const QuoteRow({required this.text, required this.businessType, required this.town, required this.tone});

  final String text;
  final String? businessType;
  final String? town;

  /// good, mixed or bad.
  final String tone;
}

/// Reads `vendor_dashboard`.
class DashboardRepository {
  const DashboardRepository(this._api);

  final PoolrApi _api;

  Future<VendorDashboard> load(String vendorId) async {
    final json = await _api.rpc<Map<String, dynamic>>('vendor_dashboard', params: {'p_vendor_id': vendorId});
    return VendorDashboard.fromJson(json);
  }
}

final dashboardRepositoryProvider = Provider<DashboardRepository>(
  (ref) => DashboardRepository(ref.watch(poolrApiProvider)),
);

/// The current vendor's dashboard figures, shared by Dashboard and Today.
final vendorDashboardProvider = FutureProvider<VendorDashboard>((ref) async {
  final vendor = ref.watch(currentVendorProvider);
  if (vendor == null) throw StateError('No vendor loaded');
  return ref.watch(dashboardRepositoryProvider).load(vendor.vendorId);
});

/// Owner and finance see money; support gets empty or null amounts.
final canSeeMoneyProvider = Provider<bool>((ref) {
  final role = ref.watch(currentVendorProvider)?.role;
  return role == 'owner' || role == 'finance';
});

/// "9 hrs ago", "40 min ago", "2 days ago".
String agoLabel(Duration d) {
  if (d.isNegative) d = Duration.zero;
  if (d.inMinutes < 60) return '${d.inMinutes} min ago';
  if (d.inHours < 24) return '${d.inHours} ${d.inHours == 1 ? 'hr' : 'hrs'} ago';
  return '${d.inDays} ${d.inDays == 1 ? 'day' : 'days'} ago';
}

/// Grade as the vendor reads it ("Good", "Requires improvement").
String gradeLabel(String? grade) => switch (grade) {
  null || '' => 'Not graded yet',
  'outstanding' => 'Outstanding',
  'good' => 'Good',
  'requires_improvement' => 'Requires improvement',
  'inadequate' => 'Inadequate',
  final g => g[0].toUpperCase() + g.substring(1).replaceAll('_', ' '),
};

Map<String, dynamic>? _map(Object? v) => v is Map ? v.cast<String, dynamic>() : null;

List<Map<String, dynamic>> _maps(Object? v) => [
  if (v is List)
    for (final e in v)
      if (e is Map) e.cast<String, dynamic>(),
];

int? _int(Object? v) => v is num ? v.round() : (v is String ? num.tryParse(v)?.round() : null);

num? _num(Object? v) => v is num ? v : (v is String ? num.tryParse(v) : null);

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;
