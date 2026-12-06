import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/backend.dart';
import 'disputes_repository.dart';

/// The three ways a vendor can answer a dispute (`respond_dispute.p_action`).
enum DisputeAction {
  refundAndClose('refund_and_close'),
  offer('offer'),
  askPoolr('ask_poolr');

  const DisputeAction(this.wire);

  /// Value sent as `p_action`.
  final String wire;
}

/// What a member asks for when they report a problem (`wanted_fix`).
enum DisputeFix {
  giveWhatPromised('give_what_promised'),
  refundThisMonth('refund_this_month'),
  leaveFree('leave_free');

  const DisputeFix(this.wire);

  /// Value in `vendor_disputes.wanted_fix`.
  final String wire;
}

/// One message on a dispute's timeline (`dispute_events`).
class DisputeEvent {
  const DisputeEvent({
    required this.actorRole,
    required this.actorName,
    required this.createdAt,
    required this.body,
    this.evidence = const [],
  });

  /// member, vendor, staff or system.
  final String actorRole;

  /// Name shown on the timeline ("Bean There Ltd", "Poolr").
  final String actorName;
  final DateTime createdAt;

  /// Written by a person: always shown as plain text.
  final String body;

  /// Paths of attached files in the private `evidence` bucket
  /// (`<uploader id>/invoice-nov.pdf`). The page shows the file name and
  /// opens a short-lived signed link.
  final List<String> evidence;
}

/// An open dispute as the vendor sees it (`disputes`).
class VendorDispute {
  const VendorDispute({
    required this.id,
    required this.poolName,
    required this.businessName,
    required this.details,
    required this.vendorReplyDue,
    required this.heldMinor,
    required this.refundMinor,
    required this.currency,
    required this.events,
    this.wantedFix,
    this.status = 'open',
    this.kind = 'member_problem',
  });

  final String id;
  final String poolName;
  final String businessName;

  /// The member's complaint, shown as the card title.
  final String details;

  /// Null on removal requests (they go straight to Poolr).
  final DateTime? vendorReplyDue;

  /// Payment paused while the case is open (£38). May be null.
  final int? heldMinor;

  /// Refund offered by "Refund … and close it" (£4): the most that can be
  /// refunded: what the member asked back (`refund_asked_minor`). Null when
  /// they asked for another fix: no amount is shown.
  final int? refundMinor;

  /// The case's currency (`currency`), else the vendor's.
  final String currency;

  /// What the member asked for (`wanted_fix`). Null when not sent.
  final DisputeFix? wantedFix;
  final List<DisputeEvent> events;

  /// open, vendor_replied or escalated.
  final String status;

  /// member_problem or vendor_removal.
  final String kind;

  /// `respond_dispute` only takes member problems that are open or
  /// already answered; escalated cases are with Poolr.
  bool get canRespond => kind == 'member_problem' && (status == 'open' || status == 'vendor_replied');
}

/// The vendor's dispute record (`vendor_dispute_record`).
class VendorDisputeRecord {
  const VendorDisputeRecord({
    required this.strikes,
    required this.upheldRatePct,
    required this.resolvedByYou,
    required this.medianDaysToFix,
  });

  final int strikes;
  final int upheldRatePct;
  final int resolvedByYou;

  /// Median days to fix, to one decimal; null before any case is resolved.
  final double? medianDaysToFix;
}

/// A finished case in the "Closed" list.
class ClosedDispute {
  const ClosedDispute({required this.month, required this.title, required this.outcome});

  final String month;
  final String title;
  final String outcome;
}

/// Everything the Disputes page shows.
class DisputesPageData {
  const DisputesPageData({
    required this.open,
    required this.record,
    required this.closed,
    this.draftReply,
    this.suggestedAction,
  });

  final List<VendorDispute> open;
  final VendorDisputeRecord record;
  final List<ClosedDispute> closed;

  /// Text already in the reply box: the board's example in sample mode
  /// only; null on real data (the box starts empty).
  final String? draftReply;

  /// Option already chosen: the board's in sample mode only; null on real
  /// data, so the vendor must pick (one click must never admit fault).
  final DisputeAction? suggestedAction;
}

/// The Disputes page for the vendor the portal is showing.
final disputesPageProvider = FutureProvider<DisputesPageData>((ref) async {
  final vendor = ref.watch(currentVendorProvider);
  if (vendor == null) throw StateError('No vendor');
  return ref
      .watch(disputesRepositoryProvider)
      .load(vendorId: vendor.vendorId, vendorName: vendor.businessName, vendorCurrency: vendor.currency);
});
