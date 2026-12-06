import 'package:poolr_core/poolr_core.dart';

import '../../l10n.dart';
import 'json.dart';

/// One `notifications` row as an Inbox message, with copy written here
/// from `kind` + `payload` (the backend sends no text). Returns null for
/// rows the member Inbox does not show: kinds it has no message for,
/// vendor-portal and staff rows, and rows missing their id or time.
///
/// CONTRACT GAP: payloads carry ids and minor amounts but no pool, vendor
/// or product names and no currency, so the copy stays generic ("Your pool
/// price dropped" rather than "Shieldbox price dropped to £24").
InboxItem? inboxItemFromRow(Map<String, Object?> row, AppLocalizations l10n) {
  final id = str(row['id']);
  final at = time(row['created_at']);
  final kind = str(row['kind']);
  if (id == null || at == null || kind == null) return null;

  // Vendor-portal and staff messages belong to those apps. A row for a
  // vendor team (vendor id, no business) is not about the member's business.
  final category = str(row['category']);
  if (category == 'vendor' || category == 'staff') return null;
  final businessId = str(row['business_id']);
  final vendorId = str(row['vendor_id']);
  if (businessId == null && vendorId != null) return null;

  final payload = object(row['payload']);
  final poolId = str(payload['pool_id']);
  final disputeId = str(payload['dispute_id']);

  final mapped = switch (kind) {
    'card.expiring' => (InboxKind.cardExpiring, l10n.inboxCardExpiringTitle, l10n.inboxCardExpiringDetail, null),
    'charge.failed' => (InboxKind.cardExpiring, l10n.inboxChargeFailedTitle, l10n.inboxChargeFailedDetail, null),
    'charge.needs_action' => (
      InboxKind.cardExpiring,
      l10n.inboxChargeNeedsActionTitle,
      l10n.inboxChargeNeedsActionDetail,
      null,
    ),
    'seat.removed_non_payment' => (
      InboxKind.cardExpiring,
      l10n.inboxSeatRemovedTitle,
      l10n.inboxSeatRemovedDetail,
      poolId,
    ),
    'charge.succeeded' => (
      InboxKind.paymentReminder,
      l10n.inboxChargeSucceededTitle,
      l10n.inboxChargeSucceededDetail,
      null,
    ),
    'pool.kicked_off' => (InboxKind.memberJoined, l10n.inboxPoolStartedTitle, l10n.inboxPoolStartedDetail, poolId),
    'pool.member_joined' => (InboxKind.memberJoined, l10n.inboxMemberJoinedTitle, l10n.inboxMemberJoinedDetail, poolId),
    'seat.offered' => (InboxKind.memberJoined, l10n.inboxSeatOfferedTitle, l10n.inboxSeatOfferedDetail, poolId),
    'pool.price_changed' => _priceChanged(payload, l10n, poolId),
    'pool.comment' => (InboxKind.comment, l10n.inboxCommentTitle, l10n.inboxCommentDetail, poolId),
    'inspection.published' => (InboxKind.report, l10n.inboxReportTitle, l10n.inboxReportDetail, vendorId),
    'dispute.vendor_replied' => (
      InboxKind.disputeUpdate,
      l10n.inboxDisputeRepliedTitle,
      l10n.inboxDisputeRepliedDetail,
      disputeId,
    ),
    'dispute.escalated' => (
      InboxKind.disputeUpdate,
      l10n.inboxDisputeEscalatedTitle,
      l10n.inboxDisputeEscalatedDetail,
      disputeId,
    ),
    'dispute.decided' => (
      InboxKind.disputeUpdate,
      l10n.inboxDisputeDecidedTitle,
      l10n.inboxDisputeDecidedDetail,
      disputeId,
    ),
    'dispute.settled' => (
      InboxKind.disputeUpdate,
      l10n.inboxDisputeSettledTitle,
      l10n.inboxDisputeSettledDetail,
      disputeId,
    ),
    // Unknown or not shown in the member Inbox yet (see the wiring report).
    _ => null,
  };
  if (mapped == null) return null;
  final (inboxKind, title, detail, subjectId) = mapped;
  return InboxItem(
    id: id,
    kind: inboxKind,
    title: title,
    detail: detail,
    at: at,
    needsAction: boolean(row['needs_action']),
    subjectId: subjectId,
  );
}

(InboxKind, String, String, String?) _priceChanged(Map<String, Object?> p, AppLocalizations l10n, String? poolId) {
  final from = integer(p['from_minor']);
  final to = integer(p['to_minor']);
  final dropped = from == null || to == null || to < from;
  return dropped
      ? (InboxKind.priceDrop, l10n.inboxPriceDroppedTitle, l10n.inboxPriceChangedDetail, poolId)
      : (InboxKind.paymentReminder, l10n.inboxPriceRoseTitle, l10n.inboxPriceChangedDetail, poolId);
}

/// All rows the Inbox shows, newest first.
List<InboxItem> inboxItemsFromRows(List<Map<String, Object?>> rows, AppLocalizations l10n) =>
    [for (final r in rows) ?inboxItemFromRow(r, l10n)]..sort((a, b) => b.at.compareTo(a.at));
