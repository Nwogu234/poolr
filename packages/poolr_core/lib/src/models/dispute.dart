import 'package:meta/meta.dart';

import 'money.dart';

/// Case statuses from the contract: open, vendor_replied, escalated,
/// decided, withdrawn.
enum DisputeStatus {
  open,
  vendorReplied,
  escalated,
  decided,
  withdrawn;

  static DisputeStatus parse(String s) => switch (s) {
    'open' => open,
    'vendor_replied' => vendorReplied,
    'escalated' => escalated,
    'decided' => decided,
    'withdrawn' => withdrawn,
    _ => throw ArgumentError('Unknown dispute status $s'),
  };

  /// Decided or withdrawn: shown under "Settled".
  bool get isSettled => this == decided || this == withdrawn;
}

/// `dispute_events.actor_role`. Claude's `ai` events are staff only: the
/// database never returns them to members, and [Dispute] drops any that
/// slip through.
enum DisputeActor {
  member,
  vendor,
  staff,
  system,
  ai;

  static DisputeActor parse(String s) =>
      DisputeActor.values.firstWhere((a) => a.name == s, orElse: () => throw ArgumentError('Unknown actor role $s'));
}

/// One entry on a case's timeline, from `dispute_events`. The body is plain
/// text and is always shown as text, never as HTML or links.
@immutable
class DisputeEvent {
  const DisputeEvent({
    required this.id,
    required this.disputeId,
    required this.actorRole,
    required this.body,
    required this.createdAt,
  });

  final String id;
  final String disputeId;
  final DisputeActor actorRole;
  final String body;
  final DateTime createdAt;
}

/// A problem the member's business reported, from `disputes` (members read
/// their own business's cases). Text fields are plain text.
@immutable
class Dispute {
  Dispute({
    required this.id,
    required this.caseNumber,
    required this.seatId,
    required this.poolId,
    required this.vendorId,
    required this.vendorName,
    required this.category,
    required this.details,
    required this.status,
    required this.openedAt,
    this.wantedFix,
    this.evidence = const [],
    this.vendorReplyDue,
    this.decideBy,
    this.outcome,
    this.refund,
    this.decidedAt,
    this.heldChargeIds = const [],
    List<DisputeEvent> events = const [],
  }) : events = List.unmodifiable(events.where((e) => e.actorRole != DisputeActor.ai));

  final String id;
  final String caseNumber;
  final String seatId;
  final String poolId;
  final String vendorId;

  /// The vendor's display name (read with the case, from `vendors.name`).
  final String vendorName;

  /// not_as_described, not_delivered, charged_wrongly, poor_support, something_else.
  final String category;
  final String details;

  /// give_what_promised, refund_this_month, leave_free.
  final String? wantedFix;

  /// Storage paths of the member's uploads (`<user id>/<file>`).
  final List<String> evidence;
  final DisputeStatus status;

  /// When the member reported it (`created_at`).
  final DateTime openedAt;
  final DateTime? vendorReplyDue;
  final DateTime? decideBy;
  final String? outcome;

  /// `refund_minor` in the pool's currency, once decided.
  final Money? refund;
  final DateTime? decidedAt;

  /// Charges frozen while the case is open; the vendor's payment is on hold.
  final List<String> heldChargeIds;

  /// The member-visible timeline, oldest first. Never holds `ai` events.
  final List<DisputeEvent> events;

  bool get paymentHeld => !status.isSettled && heldChargeIds.isNotEmpty;

  /// The vendor's first reply, if any.
  DisputeEvent? get vendorReply {
    for (final e in events) {
      if (e.actorRole == DisputeActor.vendor) return e;
    }
    return null;
  }
}

/// A refused dispute action. [code] is the error code from the server.
class DisputeException implements Exception {
  const DisputeException(this.code);

  final String code;

  static const hasPaymentDetails = 'COMMENT_HAS_PAYMENT_DETAILS';
  static const rateLimited = 'RATE_LIMITED';

  @override
  String toString() => 'DisputeException($code)';
}
