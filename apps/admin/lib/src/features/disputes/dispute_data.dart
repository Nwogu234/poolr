import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The three outcomes on the Decision card (`p_outcome` of `decide_dispute`).
enum DisputeOutcome { upheld, partlyUpheld, notUpheld }

/// A file one side attached to a message. Once wired, tapping it asks the
/// backend for a short-lived signed link to [path]; there is never a
/// stored URL in the app.
class DisputeAttachment {
  const DisputeAttachment(this.name, {this.path});

  /// File name as shown ("emails.pdf").
  final String name;

  /// Object path in the private `evidence` bucket, when known.
  final String? path;
}

/// One line of "What happened" (from `dispute_events`).
class DisputeEvent {
  const DisputeEvent({required this.date, required this.who, required this.body, this.quoted = false, this.attachment});

  /// "10 Nov".
  final String date;

  /// "Pool started", "Kettle & Co", "Escalated".
  final String who;

  /// Untrusted when [quoted]: a message from one side. Shown as plain text.
  final String body;

  /// True for a message written by the member or the vendor.
  final bool quoted;
  final DisputeAttachment? attachment;
}

/// The vendor's dispute record before this decision (`vendor_dispute_record`).
class VendorDisputeRecord {
  const VendorDisputeRecord({required this.upheld, required this.pools, required this.strikes});

  final int upheld;
  final int pools;
  final int strikes;
}

/// A4 dispute case as staff see it.
class DisputeCase {
  const DisputeCase({
    required this.id,
    required this.country,
    required this.memberName,
    required this.vendorName,
    required this.summary,
    required this.events,
    required this.aiSummary,
    required this.aiRecommendation,
    required this.aiReasons,
    required this.recommendedOutcome,
    required this.heldMinor,
    required this.partRefundMinor,
    required this.currency,
    required this.record,
  });

  final String id;

  /// Two-letter code, e.g. 'UK'.
  final String country;
  final String memberName;
  final String vendorName;

  /// Grey line under the title.
  final String summary;
  final List<DisputeEvent> events;

  /// Claude's summary, recommendation and reasons (`dispute-ai`). Untrusted,
  /// shown as plain text; a person approves every outcome.
  final String aiSummary;
  final String aiRecommendation;
  final String aiReasons;
  final DisputeOutcome recommendedOutcome;

  /// Money held from the vendor's payout, in minor units.
  final int heldMinor;

  /// Refund for a partly upheld outcome, in minor units.
  final int partRefundMinor;
  final String currency;
  final VendorDisputeRecord record;

  /// Refund to the member for [o], in minor units.
  int refundFor(DisputeOutcome o) => switch (o) {
    DisputeOutcome.upheld => heldMinor,
    DisputeOutcome.partlyUpheld => partRefundMinor,
    DisputeOutcome.notUpheld => 0,
  };

  /// Money released to the vendor for [o], in minor units.
  int releaseFor(DisputeOutcome o) => heldMinor - refundFor(o);
}

/// What a decision would do: the Money and Vendor record lines. Mirrors
/// `dispute_decision_preview`, worked out here until the call is wired.
class DecisionPreview {
  const DecisionPreview({
    required this.refundMinor,
    required this.releasedMinor,
    required this.upheld,
    required this.pools,
    required this.strikeNumber,
  });

  factory DecisionPreview.of(DisputeCase d, DisputeOutcome o) {
    final strike = o != DisputeOutcome.notUpheld;
    return DecisionPreview(
      refundMinor: d.refundFor(o),
      releasedMinor: d.releaseFor(o),
      upheld: d.record.upheld,
      pools: d.record.pools,
      strikeNumber: strike ? d.record.strikes + 1 : null,
    );
  }

  final int refundMinor;
  final int releasedMinor;
  final int upheld;
  final int pools;

  /// null when the decision gives no strike.
  final int? strikeNumber;

  /// The first strike is a warning with no fee change.
  bool get isWarning => strikeNumber == 1;

  int get upheldRatePct => pools == 0 ? 0 : (upheld * 100 / pools).round();
}

/// Sample case from board A4 until the admin views are wired.
const sampleDispute = DisputeCase(
  id: 'dsp_kettle_clearbooks',
  country: 'UK',
  memberName: 'Kettle & Co',
  vendorName: 'Clearbooks',
  summary:
      "Escalated after 5 days without agreement. Both sides' evidence is below. "
      "Your decision moves the held money and updates the vendor's record.",
  events: [
    DisputeEvent(date: '10 Nov', who: 'Pool started', body: 'Clearbooks promised setup within 5 working days.'),
    DisputeEvent(
      date: '29 Nov',
      who: 'Kettle & Co',
      body: "Still not set up. We've paid for a month we couldn't use.",
      quoted: true,
      attachment: DisputeAttachment('emails.pdf'),
    ),
    DisputeEvent(
      date: '30 Nov',
      who: 'Clearbooks',
      body: 'Their accountant sent the wrong file twice.',
      quoted: true,
      attachment: DisputeAttachment('support-log.csv'),
    ),
    DisputeEvent(date: '4 Dec', who: 'Escalated', body: "£480 held from Clearbooks' payout."),
  ],
  aiSummary:
      'The support log shows one wrong file from Kettle & Co on 14 Nov, fixed the same day. '
      "After that, Clearbooks didn't reply for 9 days. The promise in the listing was 5 working days. "
      'Similar past cases were partly upheld.',
  aiRecommendation: 'Claude recommends: partly upheld, refund £240.',
  aiReasons:
      "Both sides caused some delay, but most of it was Clearbooks'. You approve or change this; Claude never decides.",
  recommendedOutcome: DisputeOutcome.partlyUpheld,
  heldMinor: 48000,
  partRefundMinor: 24000,
  currency: 'GBP',
  record: VendorDisputeRecord(upheld: 2, pools: 64, strikes: 0),
);

/// The open case. Replaced by the admin dispute view when wiring lands.
final disputeProvider = Provider<DisputeCase>((ref) => sampleDispute);

// ---------------------------------------------------------------------------
// Second approver (C4). Refunds and payout releases over
// secondApproverLimitProvider need a second admin. The server refuses an
// approval by the requester or by anyone on that vendor's team with
// SECOND_ADMIN_REQUIRED; the screen hides Approve for them too.

enum ApprovalKind {
  refund('Refund'),
  release('Release');

  const ApprovalKind(this.label);

  final String label;
}

enum ApprovalStatus { waiting, approved, rejected }

/// One request waiting for a second approver (`decide_approval`).
class ApprovalRequest {
  const ApprovalRequest({
    required this.id,
    required this.kind,
    required this.amountMinor,
    required this.currency,
    required this.payee,
    required this.context,
    required this.requestedById,
    required this.requestedByName,
    this.vendorTeamStaffIds = const [],
    this.status = ApprovalStatus.waiting,
  });

  final String id;
  final ApprovalKind kind;
  final int amountMinor;
  final String currency;

  /// Who gets the money ("Harlow Physio", "Ledgerly").
  final String payee;

  /// What it is for ("Nimbus HR dispute", "payout").
  final String context;
  final String requestedById;
  final String requestedByName;

  /// Staff ids on the vendor's own team: they may never approve.
  final List<String> vendorTeamStaffIds;
  final ApprovalStatus status;

  /// Whether staff member [staffId] may approve (not the requester, not on
  /// the vendor's team). Otherwise SECOND_ADMIN_REQUIRED.
  bool canBeApprovedBy(String staffId) => staffId != requestedById && !vendorTeamStaffIds.contains(staffId);

  ApprovalRequest withStatus(ApprovalStatus s) => ApprovalRequest(
    id: id,
    kind: kind,
    amountMinor: amountMinor,
    currency: currency,
    payee: payee,
    context: context,
    requestedById: requestedById,
    requestedByName: requestedByName,
    vendorTeamStaffIds: vendorTeamStaffIds,
    status: s,
  );
}

/// Sample requests over the limit (approved extra C4, not on the board).
const sampleApprovals = [
  ApprovalRequest(
    id: 'apr_harlow',
    kind: ApprovalKind.refund,
    amountMinor: 62000,
    currency: 'GBP',
    payee: 'Harlow Physio',
    context: 'Nimbus HR dispute',
    requestedById: 'staff_clemence',
    requestedByName: 'Clemence Nwogu',
    vendorTeamStaffIds: ['staff_nimbus_ops'],
  ),
  ApprovalRequest(
    id: 'apr_ledgerly',
    kind: ApprovalKind.release,
    amountMinor: 124000,
    currency: 'GBP',
    payee: 'Ledgerly',
    context: 'payout',
    requestedById: 'staff_sam',
    requestedByName: 'Sam Okafor',
  ),
];

/// Requests waiting for a second approver. Replaced by the approvals view
/// when wiring lands.
final approvalRequestsProvider = Provider<List<ApprovalRequest>>((ref) => sampleApprovals);

/// The approval queue as staff act on it during this visit.
final approvalQueueProvider = NotifierProvider.autoDispose<ApprovalQueue, List<ApprovalRequest>>(ApprovalQueue.new);

class ApprovalQueue extends Notifier<List<ApprovalRequest>> {
  @override
  List<ApprovalRequest> build() => ref.watch(approvalRequestsProvider);

  /// `decide_approval(p_request_id, p_approve)`.
  void decide(String id, {required bool approve}) => state = [
    for (final r in state)
      if (r.id == id) r.withStatus(approve ? ApprovalStatus.approved : ApprovalStatus.rejected) else r,
  ];

  /// A decision over the limit joins the queue.
  void add(ApprovalRequest r) => state = [...state, r];
}
