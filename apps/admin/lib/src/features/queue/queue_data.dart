import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/admin_api.dart';
import '../../providers.dart';
import '../../routes.dart';

enum Risk { high, medium, low }

/// What kind of work a queue item is (the contract's `risk_queue` item
/// `type`), its label, and which page opens it.
enum QueueKind {
  dispute('dispute', 'Dispute', Routes.disputes),
  removalRequest('removal_request', 'Removal', Routes.disputes),
  vetting('vetting', 'Vetting', Routes.vetting),
  inspection('inspection', 'Inspection', Routes.inspections),
  // No payouts or approvals page yet: both open the disputes page for now.
  payoutHold('payout_hold', 'Payout hold', Routes.disputes),
  approval('approval', 'Approval', Routes.disputes),
  // No page of its own: stays on the queue.
  guaranteePattern('guarantee_pattern', 'Guarantee pattern', Routes.queue),
  resourcesPost('resources_post', 'Resources', Routes.resources),

  /// Fixture-only: board A1 shows an unmet-demand category row, but the
  /// contract's `type` has no such value (contract gap).
  category('category', 'Category', Routes.vendors),

  /// A type this build doesn't know yet.
  other('', 'Other', Routes.queue);

  const QueueKind(this.type, this.label, this.route);

  /// The contract's `type` value.
  final String type;
  final String label;
  final String route;

  /// The page opens one case by `?id=` (the item's `entity_id`).
  bool get opensOne => this == dispute || this == vetting || this == inspection;

  static QueueKind fromType(String? type) =>
      values.firstWhere((k) => k != other && k.type == type, orElse: () => other);
}

/// The filter pills, sent to `risk_queue` as `p_filter` (server-side).
enum QueueFilter {
  all('all'),
  disputes('disputes'),
  vetting('vetting'),
  inspections('inspections'),
  mine('mine');

  const QueueFilter(this.param);

  final String param;
}

/// One row of the risk queue (board A1).
class QueueItem {
  const QueueItem({
    required this.risk,
    required this.title,
    required this.kind,
    required this.country,
    required this.why,
    required this.due,
    this.moneyMinor,
    this.entity,
    this.entityId,
  });

  factory QueueItem.fromJson(Map<String, Object?> j) => QueueItem(
    risk: switch (j['risk']) {
      'high' => Risk.high,
      'medium' => Risk.medium,
      _ => Risk.low,
    },
    title: j['what'] as String? ?? '',
    kind: QueueKind.fromType(j['type'] as String?),
    country: displayCountryCode(j['country_code'] as String? ?? ''),
    why: j['why'] as String? ?? '',
    due: j['due'] == null ? null : DateTime.parse(j['due'] as String).toLocal(),
    moneyMinor: (j['money_minor'] as num?)?.toInt(),
    entity: j['entity'] as String?,
    entityId: j['entity_id'] as String?,
  );

  final Risk risk;

  /// `what`.
  final String title;
  final QueueKind kind;

  /// Two-letter code, e.g. 'UK'.
  final String country;

  /// Why it's here, in a few words (Claude's sort reason).
  final String why;

  /// Deadline, or null when there is none.
  final DateTime? due;
  final int? moneyMinor;
  final String? entity;
  final String? entityId;

  /// Where Open goes: the page for this kind of work, opened on this item
  /// when that page can show one case.
  String get openLocation =>
      entityId != null && kind.opensOne ? '${kind.route}?id=${Uri.encodeQueryComponent(entityId!)}' : kind.route;

  bool overdueAt(DateTime now) => due != null && due!.isBefore(now);

  /// Due text as the board shows it ("Overdue 1 day", "Overdue 3 hrs",
  /// "Today", "Tue 8 Dec", "–").
  String dueLabel(DateTime now) {
    final d = due;
    if (d == null) return '–';
    if (d.isBefore(now)) {
      final late = now.difference(d);
      if (late.inHours < 24) {
        final h = late.inHours < 1 ? 1 : late.inHours;
        return 'Overdue $h ${h == 1 ? 'hr' : 'hrs'}';
      }
      final days = late.inDays;
      return 'Overdue $days ${days == 1 ? 'day' : 'days'}';
    }
    if (d.year == now.year && d.month == now.month && d.day == now.day) return 'Today';
    return DateFormat('EEE d MMM').format(d);
  }
}

/// The figures above the queue and the rows in it (`risk_queue`).
class QueueSummary {
  const QueueSummary({
    required this.overdue,
    required this.paymentsOnHoldMinor,
    required this.openDisputes,
    required this.inspectionsDueThisMonth,
    required this.items,
    this.waiting,
    this.counts = const {},
  });

  factory QueueSummary.fromJson(Map<String, Object?> j) {
    final t = j['totals'].asMap;
    final counts = (j['fixture_only_counts'] as Map?)?.cast<String, Object?>() ?? const {};
    return QueueSummary(
      overdue: (t['overdue'] as num?)?.toInt() ?? 0,
      paymentsOnHoldMinor: (t['payments_on_hold'] as num?)?.toInt() ?? 0,
      openDisputes: (t['open_disputes'] as num?)?.toInt() ?? 0,
      inspectionsDueThisMonth: (t['inspections_due_this_month'] as num?)?.toInt() ?? 0,
      items: j['items'].asMapList.map(QueueItem.fromJson).toList(),
      waiting: (j['fixture_only_waiting'] as num?)?.toInt(),
      counts: {
        for (final f in QueueFilter.values)
          if (counts[f.param] case final num n) f: n.toInt(),
      },
    );
  }

  final int overdue;
  final int paymentsOnHoldMinor;
  final int openDisputes;
  final int inspectionsDueThisMonth;

  /// Sorted by risk to members' money first, then by deadline (server).
  final List<QueueItem> items;

  /// Fixture-only `fixture_only_waiting`: the contract has no "waiting"
  /// total (contract gap). null when the server doesn't send it.
  final int? waiting;

  /// Fixture-only `fixture_only_counts`: items per filter pill; the
  /// contract has no per-filter counts (contract gap).
  final Map<QueueFilter, int> counts;
}

/// Reads the risk queue through the admin API.
class QueueRepository {
  const QueueRepository(this._api);

  final AdminApi _api;

  Future<QueueSummary> riskQueue({String? countryCode, QueueFilter filter = QueueFilter.all, int? limit}) async {
    final json = await _api.rpc('risk_queue', {
      'p_country_code': countryCode,
      'p_filter': filter.param,
      'p_limit': ?limit,
    });
    return QueueSummary.fromJson(json.asMap);
  }
}

final queueRepositoryProvider = Provider<QueueRepository>((ref) => QueueRepository(ref.watch(adminApiProvider)));

/// The queue for one filter pill, in the side menu's country (null = all).
final queueProvider = FutureProvider.autoDispose.family<QueueSummary, QueueFilter>((ref, filter) {
  final country = ref.watch(countryFilterProvider);
  return ref.watch(queueRepositoryProvider).riskQueue(countryCode: country?.dbCode, filter: filter);
});

/// Count on the "Risk queue" link in the side navigation (0 while loading).
final queueCountProvider = Provider<int>((ref) {
  final q = ref.watch(queueProvider(QueueFilter.all)).value;
  if (q == null) return 0;
  return q.waiting ?? q.items.length;
});
