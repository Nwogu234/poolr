import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The three ways a vendor can answer a dispute (`respond_dispute.p_action`).
enum DisputeAction {
  refundAndClose('refund_and_close'),
  offer('offer'),
  askPoolr('ask_poolr');

  const DisputeAction(this.wire);

  /// Value sent as `p_action`.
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

  /// File names of attached evidence ("invoice-nov.pdf").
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
    required this.vendorReplyDueLabel,
    required this.heldMinor,
    required this.refundMinor,
    required this.currency,
    required this.events,
  });

  final String id;
  final String poolName;
  final String businessName;

  /// The member's complaint, shown as the card title.
  final String details;
  final DateTime vendorReplyDue;

  /// Deadline as the board prints it ("Wed 10 Dec"). The board says Wed, but
  /// 10 Dec 2026 is a Thursday, so the label is kept as data until the real
  /// `vendor_reply_due` is wired in.
  final String vendorReplyDueLabel;

  /// Payment paused while the case is open (£38).
  final int heldMinor;

  /// Refund the member asks for (£4).
  final int refundMinor;
  final String currency;
  final List<DisputeEvent> events;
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
  final int medianDaysToFix;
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
    required this.draftReply,
    required this.suggestedAction,
  });

  final List<VendorDispute> open;
  final VendorDisputeRecord record;
  final List<ClosedDispute> closed;

  /// Text already in the reply box on the board.
  final String draftReply;

  /// Option selected on the board.
  final DisputeAction suggestedAction;
}

/// Sample data from board V7, replaced by Supabase reads when wired.
final disputesPageProvider = Provider<DisputesPageData>(
  (ref) => DisputesPageData(
    open: [
      VendorDispute(
        id: 'dsp_bean_there_nov',
        poolName: 'York Cafés pool',
        businessName: 'Bean There Ltd',
        details: '"Charged for 6 payslips, our plan covers 5"',
        vendorReplyDue: DateTime(2026, 12, 10),
        vendorReplyDueLabel: 'Wed 10 Dec',
        heldMinor: 3800,
        refundMinor: 400,
        currency: 'GBP',
        events: [
          DisputeEvent(
            actorRole: 'member',
            actorName: 'Bean There Ltd',
            createdAt: DateTime(2026, 12, 3, 9),
            body:
                'November invoice shows 6 payslips at £4 extra. The listing says up to 5 included. Asking for £4 back.',
            evidence: const ['invoice-nov.pdf'],
          ),
          DisputeEvent(
            actorRole: 'system',
            actorName: 'Poolr',
            createdAt: DateTime(2026, 12, 3, 9, 1),
            body: "Only Bean There's November payment (£38) is paused while this is open. Everything else pays as normal.",
          ),
        ],
      ),
    ],
    record: const VendorDisputeRecord(strikes: 0, upheldRatePct: 0, resolvedByYou: 3, medianDaysToFix: 1),
    closed: const [
      ClosedDispute(month: 'Oct', title: 'Late setup, Leeds', outcome: 'Resolved by you'),
      ClosedDispute(month: 'Aug', title: 'Wrong VAT rate', outcome: 'Resolved by you'),
      ClosedDispute(month: 'Jul', title: 'Login issue', outcome: 'Resolved by you'),
    ],
    draftReply: 'Sorry, our billing counted a leaver twice. Refunded, and fixed for everyone.',
    suggestedAction: DisputeAction.refundAndClose,
  ),
);
