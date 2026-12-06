import 'package:poolr_core/poolr_core.dart';

/// Named columns read from `disputes` (docs/contract/data-model.md; `id` and
/// `created_at` are on every table). Never `select('*')`.
const disputeColumns = [
  'id',
  'case_number',
  'seat_id',
  'pool_id',
  'vendor_id',
  'category',
  'details',
  'wanted_fix',
  'evidence',
  'status',
  'vendor_reply_due',
  'decide_by',
  'outcome',
  'refund_minor',
  'decided_at',
  'held_charge_ids',
  'created_at',
];

/// Named columns read from `dispute_events`.
const disputeEventColumns = ['id', 'dispute_id', 'actor_role', 'body', 'created_at'];

/// What a case needs from outside `disputes`: the vendor's name and the
/// pool's currency (for `refund_minor`).
typedef DisputeExtras = ({String vendorName, String? currency});

/// A `dispute_events` row, or null for anything a member must not see: the
/// staff-only `ai` events (even if the database returned one) and roles
/// this app doesn't know.
DisputeEvent? disputeEventFromJson(Map<String, Object?> row) {
  final role = row['actor_role'];
  if (role is! String || role == DisputeActor.ai.name) return null;
  final actor = DisputeActor.values.where((a) => a.name == role).firstOrNull;
  if (actor == null) return null;
  return DisputeEvent(
    id: '${row['id']}',
    disputeId: '${row['dispute_id']}',
    actorRole: actor,
    body: (row['body'] as String?) ?? '',
    createdAt: parseUtc(row['created_at'])!,
  );
}

/// A `disputes` row with its timeline (oldest first, never `ai`).
Dispute disputeFromJson(
  Map<String, Object?> row, {
  required DisputeExtras extras,
  List<DisputeEvent> events = const [],
}) {
  final refundMinor = (row['refund_minor'] as num?)?.toInt();
  final currency = extras.currency;
  return Dispute(
    id: '${row['id']}',
    caseNumber: '${row['case_number']}',
    seatId: '${row['seat_id']}',
    poolId: '${row['pool_id']}',
    vendorId: '${row['vendor_id']}',
    vendorName: extras.vendorName,
    category: row['category'] as String? ?? 'something_else',
    details: row['details'] as String? ?? '',
    wantedFix: row['wanted_fix'] as String?,
    evidence: _strings(row['evidence']),
    status: DisputeStatus.parse(row['status']! as String),
    openedAt: parseUtc(row['created_at'])!,
    vendorReplyDue: parseUtc(row['vendor_reply_due']),
    decideBy: parseUtc(row['decide_by']),
    outcome: row['outcome'] as String?,
    // No currency known (pool not in my_pools and its product unreadable):
    // hide the refund line rather than guess a currency.
    refund: refundMinor == null || currency == null ? null : Money(refundMinor, currency),
    decidedAt: parseUtc(row['decided_at']),
    heldChargeIds: _strings(row['held_charge_ids']),
    events: [...events]..sort((a, b) => a.createdAt.compareTo(b.createdAt)),
  );
}

/// Seat statuses that can be reported on now.
const _reportableNow = {'active', 'notice'};

/// A `my_pools` row the member may report on: active or on notice, or left
/// in the 90 days before [now]. Null otherwise.
///
/// CONTRACT GAP: there is no `reportable_pools` view. `my_pools` has no brand
/// colour (falls back to Poolr blue), no `pools.started_at` (its `start_at`
/// is the seats-to-start count, so "live since" is hidden) and no left date
/// (`leaves_at` stands in for it).
ReportablePool? reportablePoolFromMyPoolsJson(
  Map<String, Object?> row, {
  required DateTime now,
  int vendorReplyWorkingDays = 2,
}) {
  final status = row['seat_status'];
  if (status is! String) return null;
  if (!_reportableNow.contains(status)) {
    if (status != 'left') return null;
    final left = parseUtc(row['leaves_at']);
    if (left == null || now.toUtc().difference(left) > const Duration(days: 90)) return null;
  }
  final minor = (row['price_now_minor'] as num?)?.toInt();
  final currency = row['currency'] as String?;
  if (minor == null || currency == null) return null;
  return ReportablePool(
    seatId: '${row['seat_id']}',
    poolId: '${row['pool_id']}',
    vendorName: row['vendor_name'] as String? ?? '',
    vendorBrandColor: fallbackBrandColor,
    price: Money(minor, currency),
    vendorReplyWorkingDays: vendorReplyWorkingDays,
  );
}

/// Poolr blue, used where the contract carries no vendor brand colour.
const fallbackBrandColor = 0xFF184CB1;

/// `report_problem`'s `{dispute_id, case_number, vendor_reply_due, held_minor}`.
ReportProblemResult reportProblemResultFromJson(Map<String, Object?> json) {
  final caseNumber = json['case_number'];
  return ReportProblemResult(
    disputeId: '${json['dispute_id']}',
    caseNumber: caseNumber is num ? caseNumber.toInt() : int.parse('$caseNumber'),
    vendorReplyDue: parseUtc(json['vendor_reply_due'])!,
    heldMinor: (json['held_minor'] as num?)?.toInt() ?? 0,
  );
}

/// The rule value for `dispute.vendor_reply_working_days` from `rules` rows:
/// the member's country first, then the all-countries row (null
/// `country_code`), else [fallback].
int vendorReplyWorkingDaysFromRules(List<Map<String, Object?>> rows, {String? countryCode, int fallback = 2}) {
  int? valueOf(Map<String, Object?>? row) {
    final v = row?['value'];
    return switch (v) {
      num() => v.toInt(),
      String() => int.tryParse(v),
      _ => null,
    };
  }

  final own = rows.where((r) => countryCode != null && r['country_code'] == countryCode).firstOrNull;
  final all = rows.where((r) => r['country_code'] == null).firstOrNull;
  return valueOf(own) ?? valueOf(all) ?? fallback;
}

/// ISO 8601 (UTC) to [DateTime] in UTC; null stays null.
DateTime? parseUtc(Object? value) => value == null ? null : DateTime.parse('$value').toUtc();

List<String> _strings(Object? value) => value is List ? [for (final v in value) '$v'] : const [];
