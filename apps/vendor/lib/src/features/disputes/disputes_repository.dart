import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import '../../data/backend.dart';
import 'disputes_data.dart';

final disputesRepositoryProvider = Provider<DisputesRepository>(
  (ref) => DisputesRepository(ref.watch(poolrApiProvider)),
);

/// Board V7 over the backend: `vendor_disputes`, `vendor_dispute_record`,
/// the open cases' `dispute_events`, and `respond_dispute`.
class DisputesRepository {
  DisputesRepository(this._api);

  final PoolrApi _api;

  /// Columns read from `dispute_events` (RLS: the case's parties; `ai`
  /// rows are staff only).
  static const eventColumns = ['id', 'dispute_id', 'actor_role', 'body', 'evidence', 'created_at'];

  /// Private bucket the case files live in.
  static const evidenceBucket = 'evidence';

  /// Signed links are made when a file is opened, so they can be short.
  static const evidenceLinkExpiry = Duration(minutes: 1);

  static const _openStatuses = {'open', 'vendor_replied', 'escalated'};

  Future<DisputesPageData> load({
    required String vendorId,
    required String vendorName,
    String vendorCurrency = 'GBP',
  }) async {
    final params = {'p_vendor_id': vendorId};
    final (list, record) = await (
      _api.rpc<List<dynamic>>('vendor_disputes', params: params),
      _api.rpc<Map<String, dynamic>>('vendor_dispute_record', params: params),
    ).wait;
    final rows = [for (final r in list) (r as Map).cast<String, Object?>()];
    final openRows = rows.where((r) => _openStatuses.contains(r['status'])).toList();
    final events = await Future.wait([for (final r in openRows) loadEvents(r['dispute_id']! as String)]);
    return DisputesPageData(
      open: [
        for (final (i, r) in openRows.indexed)
          disputeFromJson(
            r,
            currency: vendorCurrency,
            events: eventsFromRows(events[i], memberName: _str(r['business_name']), vendorName: vendorName),
          ),
      ],
      record: recordFromJson(record),
      closed: [for (final r in rows.where((r) => !_openStatuses.contains(r['status']))) closedFromJson(r)],
      // TODO(contract): the board pre-fills an example reply and picks
      // "Refund and close it"; nothing in the backend suggests a reply.
      draftReply: 'Sorry, our billing counted a leaver twice. Refunded, and fixed for everyone.',
      suggestedAction: DisputeAction.refundAndClose,
    );
  }

  /// One case's timeline, oldest first, never with staff-only `ai` notes.
  Future<List<Map<String, Object?>>> loadEvents(String disputeId) =>
      _api.select('dispute_events', columns: eventColumns, eq: {'dispute_id': disputeId}, orderBy: 'id');

  /// `respond_dispute`. Returns the new status.
  Future<String?> respond({
    required String disputeId,
    required DisputeAction action,
    required String body,
    int? refundMinor,
  }) async {
    final result = await _api.rpc<Map<String, dynamic>>(
      'respond_dispute',
      params: {
        'p_dispute_id': disputeId,
        'p_action': action.wire,
        'p_body': body,
        if (action == DisputeAction.refundAndClose && refundMinor != null) 'p_refund_minor': refundMinor,
        // TODO(contract): "Explain and offer something else" has no choice
        // of fix on the board, but `offer` needs `p_offer_fix`; we offer to
        // give what was promised.
        if (action == DisputeAction.offer) 'p_offer_fix': 'give_what_promised',
      },
    );
    return result['status'] as String?;
  }

  /// A short-lived link to one case file.
  Future<String> evidenceLink(String path) => _api.signedUrl(evidenceBucket, path, expiresIn: evidenceLinkExpiry);

  static VendorDispute disputeFromJson(
    Map<String, Object?> j, {
    required List<DisputeEvent> events,
    String currency = 'GBP',
  }) {
    final held = _int(j['held_minor']);
    return VendorDispute(
      id: j['dispute_id']! as String,
      poolName: _str(j['pool_label']),
      businessName: _str(j['business_name']),
      details: _title(j),
      vendorReplyDue: _date(j['vendor_reply_due']),
      heldMinor: held,
      // TODO(contract): `vendor_disputes` has no amount the member asks
      // for; `refund_asked_minor` is a proposed field. Until then the
      // refund is the payment on hold.
      refundMinor: _int(j['refund_asked_minor']) ?? held,
      // TODO(contract): `vendor_disputes` has no `currency`; the vendor's is used.
      currency: (j['currency'] as String?) ?? currency,
      events: events,
      status: _str(j['status']),
      kind: (j['kind'] as String?) ?? 'member_problem',
    );
  }

  static List<DisputeEvent> eventsFromRows(
    List<Map<String, Object?>> rows, {
    required String memberName,
    required String vendorName,
  }) => [
    for (final r in rows)
      if (r['actor_role'] case final String role when role != 'ai')
        DisputeEvent(
          actorRole: role,
          actorName: switch (role) {
            'member' => memberName,
            'vendor' => vendorName,
            _ => 'Poolr',
          },
          createdAt: _date(r['created_at']) ?? DateTime.fromMillisecondsSinceEpoch(0),
          body: _str(r['body']),
          evidence: [for (final p in (r['evidence'] as List?) ?? const []) '$p'],
        ),
  ];

  static VendorDisputeRecord recordFromJson(Map<String, Object?> j) => VendorDisputeRecord(
    strikes: _int(j['strikes']) ?? 0,
    upheldRatePct: _int(j['upheld_rate_pct']) ?? 0,
    resolvedByYou: _int(j['resolved_by_you']) ?? 0,
    medianDaysToFix: (j['median_days_to_fix'] as num?)?.toDouble(),
  );

  static ClosedDispute closedFromJson(Map<String, Object?> j) {
    final created = _date(j['created_at']);
    return ClosedDispute(
      month: created == null ? '' : DateFormat('MMM').format(created),
      title: _title(j),
      outcome: switch ((j['status'], j['outcome'])) {
        ('withdrawn', _) => 'Withdrawn',
        (_, 'upheld') => 'Upheld',
        (_, 'partly_upheld') => 'Partly upheld',
        (_, 'not_upheld') => 'Not upheld',
        // Decided with no Poolr outcome: the vendor settled it.
        _ => 'Resolved by you',
      },
    );
  }

  /// TODO(contract): `vendor_disputes` has no short title for a case
  /// ("Wrong VAT rate"); `title` is a proposed field. Until then the
  /// category names the case.
  static String _title(Map<String, Object?> j) {
    if (j['title'] case final String t when t.trim().isNotEmpty) return t;
    if (j['kind'] == 'vendor_removal') return 'Removal request';
    return switch (j['category']) {
      'not_as_described' => 'Not as described',
      'not_delivered' => 'Not delivered',
      'charged_wrongly' => 'Charged wrongly',
      'poor_support' => 'Poor support',
      _ => 'Something else',
    };
  }

  static String _str(Object? v) => v is String ? v : '';
  static int? _int(Object? v) => v is num ? v.round() : null;
  static DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;
}
