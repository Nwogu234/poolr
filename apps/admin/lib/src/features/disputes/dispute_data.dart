import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/staff_session.dart';
import '../../data/admin_api.dart';
import '../../providers.dart';
import '../../router.dart';

/// The three outcomes on the Decision card (`p_outcome` of `decide_dispute`,
/// the `dispute_outcome` enum).
enum DisputeOutcome {
  upheld('upheld'),
  partlyUpheld('partly_upheld'),
  notUpheld('not_upheld');

  const DisputeOutcome(this.api);

  /// The contract's value.
  final String api;

  static DisputeOutcome? fromApi(String? s) => switch (s) {
    'upheld' => upheld,
    'partly_upheld' => partlyUpheld,
    'not_upheld' => notUpheld,
    _ => null,
  };
}

/// A file one side attached to a message. Tapping it asks the backend for a
/// short-lived signed link to [path]; there is never a stored URL in the app.
class DisputeAttachment {
  const DisputeAttachment(this.name, {this.path});

  /// From an object path in the private `evidence` bucket
  /// (`dispute/{dispute_id}/…`): shown by its file name.
  factory DisputeAttachment.fromPath(String path) => DisputeAttachment(path.split('/').last, path: path);

  /// File name as shown ("emails.pdf").
  final String name;

  /// Object path in the private `evidence` bucket, when known.
  final String? path;
}

/// One line of "What happened" (a `dispute_events` row that is not Claude's).
class DisputeEvent {
  const DisputeEvent({required this.date, required this.who, required this.body, this.quoted = false, this.attachment});

  /// From a `dispute_events` row. Member and vendor lines are their own
  /// words (quoted, untrusted); Poolr's and the system's are not.
  factory DisputeEvent.fromJson(Map<String, Object?> j, {required String memberName, required String vendorName}) {
    final role = j['actor_role'] as String? ?? 'system';
    final evidence = (j['evidence'] as List?)?.cast<String>() ?? const [];
    return DisputeEvent(
      date: shortDate(DateTime.parse(j['created_at']! as String)),
      who: switch (role) {
        'member' => memberName,
        'vendor' => vendorName,
        'staff' => 'Poolr',
        // Contract gap: system lines carry no label ("Pool started",
        // "Escalated"); fixture-only until Backend adds one.
        _ => j['fixture_label'] as String? ?? 'Update',
      },
      body: j['body'] as String? ?? '',
      quoted: role == 'member' || role == 'vendor',
      attachment: evidence.isEmpty ? null : DisputeAttachment.fromPath(evidence.first),
    );
  }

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

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "10 Nov" (UTC date).
String shortDate(DateTime t) {
  final d = t.toUtc();
  return '${d.day} ${_months[d.month - 1]}';
}

/// Claude's note on an escalated case: the latest `dispute_events` row with
/// actor_role 'ai' (staff only). The server writes it as
/// "summary\n\nClaude recommends: partly upheld, refund 24000 (minor units).\nreasons\n(fixed line)".
/// Untrusted text, shown as plain text; a person approves every outcome.
class ClaudeNote {
  const ClaudeNote({
    required this.summary,
    required this.recommendationLine,
    required this.reasons,
    this.recommendedOutcome,
    this.recommendedRefundMinor,
  });

  factory ClaudeNote.parse(String body) {
    const marker = '\n\nClaude recommends: ';
    final at = body.indexOf(marker);
    if (at < 0) return ClaudeNote(summary: body.trim(), recommendationLine: null, reasons: '');
    final summary = body.substring(0, at).trim();
    final rest = body.substring(at + 2).split('\n');
    final line = rest.first.trim();
    final reasons = rest.skip(1).map((l) => l.trim()).where((l) => l.isNotEmpty && l != serverFootnote).join(' ');
    final m = RegExp(r'^Claude recommends: (upheld|partly upheld|not upheld)(?:, refund (\d+) \(minor units\))?\.$')
        .firstMatch(line);
    return ClaudeNote(
      summary: summary,
      recommendationLine: line,
      reasons: reasons,
      recommendedOutcome: m == null ? null : DisputeOutcome.fromApi(m.group(1)!.replaceAll(' ', '_')),
      recommendedRefundMinor: m?.group(2) == null ? null : int.parse(m!.group(2)!),
    );
  }

  /// The fixed last line the server adds; the screen says it to the
  /// reviewer in its own words instead.
  static const serverFootnote = 'A Poolr reviewer approves or changes this; Claude never decides.';

  final String summary;

  /// "Claude recommends: …" as written, or null when the note has none.
  final String? recommendationLine;
  final String reasons;
  final DisputeOutcome? recommendedOutcome;
  final int? recommendedRefundMinor;
}

/// A4 dispute case as staff see it: a `disputes` row, the member's business,
/// the vendor, its `dispute_events`, and the money on hold now.
class DisputeCase {
  const DisputeCase({
    required this.id,
    required this.country,
    required this.memberName,
    required this.vendorName,
    required this.summary,
    required this.events,
    required this.claude,
    required this.heldMinor,
    required this.currency,
    this.wantedFix,
  });

  final String id;

  /// Two-letter code, e.g. 'UK'.
  final String country;
  final String memberName;
  final String vendorName;

  /// Grey line under the title.
  final String summary;
  final List<DisputeEvent> events;

  /// Claude's summary and recommendation, when it has written one.
  final ClaudeNote? claude;

  /// Money still held for this case, in minor units
  /// (`dispute_decision_preview.held_minor`).
  final int heldMinor;
  final String currency;

  /// What the member asked for (`disputes.wanted_fix`).
  final String? wantedFix;

  /// The outcome picked when the page opens: Claude's recommendation.
  DisputeOutcome? get recommendedOutcome => claude?.recommendedOutcome;

  /// Refund for a partly upheld outcome: Claude's recommended refund, or
  /// half the hold. (Contract gap: the board has no refund field.)
  int get partRefundMinor {
    final ai = claude?.recommendedRefundMinor;
    if (claude?.recommendedOutcome == DisputeOutcome.partlyUpheld && ai != null && ai <= heldMinor) return ai;
    return heldMinor ~/ 2;
  }

  /// Refund to the member for [o], in minor units.
  int refundFor(DisputeOutcome o) => switch (o) {
    DisputeOutcome.upheld => heldMinor,
    DisputeOutcome.partlyUpheld => partRefundMinor,
    DisputeOutcome.notUpheld => 0,
  };

  /// Money released to the vendor for [o], in minor units.
  int releaseFor(DisputeOutcome o) => heldMinor - refundFor(o);

  /// A strike goes with every upheld or partly upheld outcome.
  bool strikeFor(DisputeOutcome o) => o != DisputeOutcome.notUpheld;

  /// `p_fix` for [o]: none when not upheld, what the member asked for when
  /// upheld, a refund for this month when partly upheld. (Contract gap: the
  /// board has no fix choice.)
  String? fixFor(DisputeOutcome o) => switch (o) {
    DisputeOutcome.notUpheld => null,
    DisputeOutcome.upheld => wantedFix ?? 'refund_this_month',
    DisputeOutcome.partlyUpheld => 'refund_this_month',
  };
}

/// What a decision would do: the Money and Vendor record lines, from
/// `dispute_decision_preview`.
class DecisionPreview {
  const DecisionPreview({
    required this.heldMinor,
    required this.refundMinor,
    required this.releasedMinor,
    required this.upheld,
    required this.pools,
    required this.strikeNumber,
    required this.isWarning,
    this.penaltyFeeBps,
    this.suspends = false,
  });

  factory DecisionPreview.fromJson(Map<String, Object?> j) => DecisionPreview(
    heldMinor: (j['held_minor']! as num).toInt(),
    refundMinor: (j['refund_minor']! as num).toInt(),
    releasedMinor: (j['released_minor']! as num).toInt(),
    upheld: (j['upheld']! as num).toInt(),
    pools: (j['pools']! as num).toInt(),
    strikeNumber: (j['strike_number'] as num?)?.toInt(),
    isWarning: j['is_warning'] as bool? ?? false,
    penaltyFeeBps: (j['penalty_fee_bps'] as num?)?.toInt(),
    suspends: j['suspends'] as bool? ?? false,
  );

  final int heldMinor;
  final int refundMinor;
  final int releasedMinor;

  /// The vendor's upheld cases and pools once this decision is made.
  final int upheld;
  final int pools;

  /// null when the decision gives no strike.
  final int? strikeNumber;

  /// The strike is still a warning (no fee change).
  final bool isWarning;

  /// The penalty fee this strike brings in, or null for no fee change.
  final int? penaltyFeeBps;

  /// This strike suspends the vendor.
  final bool suspends;

  int get upheldRatePct => pools == 0 ? 0 : (upheld * 100 / pools).round();
}

/// What `decide_dispute` returned.
class DisputeDecision {
  const DisputeDecision({required this.status, required this.refundMinor, required this.requestedRefundMinor});

  factory DisputeDecision.fromJson(Map<String, Object?> j, {required int requestedRefundMinor}) => DisputeDecision(
    status: j['status'] as String? ?? '',
    refundMinor: (j['refund_minor'] as num?)?.toInt() ?? 0,
    requestedRefundMinor: requestedRefundMinor,
  );

  final String status;

  /// Refund cleared to go now. Any part over the second-approver limit is
  /// not counted until a second admin approves it (C4).
  final int refundMinor;
  final int requestedRefundMinor;

  /// Part of the refund waits in `approval_requests` for a second admin.
  bool get waitingForSecondApprover => refundMinor < requestedRefundMinor;
}

/// Which case the page shows: a dispute id, or null for the escalated case
/// due first.
final disputeIdProvider = Provider<String?>((ref) => ref.watch(routeIdProvider));

/// Reads and writes for A4 through [AdminApi].
class DisputeRepository {
  const DisputeRepository(this._api);

  final AdminApi _api;

  /// Table read `disputes`: the case by [id], or the escalated case due
  /// first. Then `businesses`, `vendors` and `dispute_events` for it, and a
  /// `dispute_decision_preview` for the money on hold now. null when no
  /// case is waiting.
  Future<DisputeCase?> loadCase({String? id}) async {
    final rows = (await _api.rpc('table:disputes', {
      if (id != null) 'id': id else 'status': 'escalated',
      'order': 'decide_by',
      'limit': 1,
    })).asMapList;
    if (rows.isEmpty) return null;
    final d = rows.first;
    final disputeId = d['id']! as String;
    final results = await Future.wait([
      _api.rpc('table:businesses', {'id': d['business_id']}),
      _api.rpc('table:vendors', {'id': d['vendor_id']}),
      _api.rpc('table:dispute_events', {'dispute_id': disputeId, 'order': 'id'}),
      _api.rpc('dispute_decision_preview', {
        'p_dispute_id': disputeId,
        'p_outcome': DisputeOutcome.notUpheld.api,
        'p_refund_minor': 0,
        'p_give_strike': false,
      }),
    ]);
    final business = results[0].asMapList.firstOrNull ?? const {};
    final vendor = results[1].asMapList.firstOrNull ?? const {};
    final eventRows = results[2].asMapList;
    final held = DecisionPreview.fromJson(results[3].asMap).heldMinor;

    final memberName = business['name'] as String? ?? 'The member';
    final vendorName = vendor['trading_name'] as String? ?? vendor['business_name'] as String? ?? 'The vendor';
    final country = displayCountryCode(vendor['country_code'] as String? ?? business['country_code'] as String? ?? '');
    final ai = eventRows.where((e) => e['actor_role'] == 'ai').lastOrNull;
    return DisputeCase(
      id: disputeId,
      country: country,
      memberName: memberName,
      vendorName: vendorName,
      summary: _summary(d),
      events: [
        for (final e in eventRows)
          if (e['actor_role'] != 'ai') DisputeEvent.fromJson(e, memberName: memberName, vendorName: vendorName),
      ],
      claude: ai == null ? null : ClaudeNote.parse(ai['body'] as String? ?? ''),
      heldMinor: held,
      currency: AdminCountry.values.where((c) => c.code == country).firstOrNull?.currency ?? 'GBP',
      wantedFix: d['wanted_fix'] as String?,
    );
  }

  static String _summary(Map<String, Object?> d) {
    const rest = "Both sides' evidence is below. Your decision moves the held money and updates the vendor's record.";
    final opened = DateTime.tryParse(d['created_at'] as String? ?? '');
    final escalated = DateTime.tryParse(d['escalate_at'] as String? ?? '');
    if (opened == null || escalated == null) return 'Escalated without agreement. $rest';
    final days = escalated.difference(opened).inDays;
    return 'Escalated after $days ${days == 1 ? 'day' : 'days'} without agreement. $rest';
  }

  /// `dispute_decision_preview`.
  Future<DecisionPreview> preview(String disputeId, DisputeOutcome outcome, int refundMinor, bool giveStrike) async =>
      DecisionPreview.fromJson(
        (await _api.rpc('dispute_decision_preview', {
          'p_dispute_id': disputeId,
          'p_outcome': outcome.api,
          'p_refund_minor': refundMinor,
          'p_give_strike': giveStrike,
        })).asMap,
      );

  /// `decide_dispute`.
  Future<DisputeDecision> decide(DisputeCase d, DisputeOutcome outcome, String note) async {
    final refund = d.refundFor(outcome);
    final result = await _api.rpc('decide_dispute', {
      'p_dispute_id': d.id,
      'p_outcome': outcome.api,
      'p_fix': d.fixFor(outcome),
      'p_refund_minor': refund,
      'p_give_strike': d.strikeFor(outcome),
      'p_note': note,
    });
    return DisputeDecision.fromJson(result.asMap, requestedRefundMinor: refund);
  }

  /// `approval_queue()`: refunds and payout releases waiting for a second
  /// approver (C4). Finance and admin only; the screen never asks for an
  /// inspector.
  Future<List<ApprovalRequest>> pendingApprovals() async =>
      (await _api.rpc('approval_queue')).asMapList.map(ApprovalRequest.fromJson).toList();

  /// `decide_approval`. Returns the new status.
  Future<ApprovalStatus> decideApproval(String requestId, {required bool approve}) async {
    final result = await _api.rpc('decide_approval', {'p_request_id': requestId, 'p_approve': approve});
    return ApprovalStatus.fromApi(result.asMap['status'] as String?) ??
        (approve ? ApprovalStatus.approved : ApprovalStatus.rejected);
  }
}

final disputeRepositoryProvider = Provider<DisputeRepository>((ref) => DisputeRepository(ref.watch(adminApiProvider)));

/// The open case (null when nothing is waiting).
final disputeCaseProvider = FutureProvider.autoDispose<DisputeCase?>(
  (ref) => ref.watch(disputeRepositoryProvider).loadCase(id: ref.watch(disputeIdProvider)),
);

/// The Money and Vendor record lines for one choice on the Decision card.
typedef PreviewArgs = ({String disputeId, DisputeOutcome outcome, int refundMinor, bool giveStrike});

final decisionPreviewProvider = FutureProvider.autoDispose.family<DecisionPreview, PreviewArgs>(
  (ref, a) => ref.watch(disputeRepositoryProvider).preview(a.disputeId, a.outcome, a.refundMinor, a.giveStrike),
);

// ---------------------------------------------------------------------------
// Second approver (C4). Refunds and payout releases over
// secondApproverLimitProvider need a second person (finance or admin). The
// server refuses an approval by the requester with SECOND_ADMIN_REQUIRED and
// anyone on that vendor's team with NOT_ALLOWED; the screen hides Approve for
// them too, from `is_mine` and `on_vendor_team`. The server stays the gate.

enum ApprovalKind {
  refund('Refund'),
  release('Release'),

  /// A kind this version of the portal doesn't know: shown, never decided.
  unknown('Request');

  const ApprovalKind(this.label);

  final String label;

  static ApprovalKind fromApi(String? s) => switch (s) {
    'refund' => refund,
    'payout_release' => release,
    _ => unknown,
  };
}

enum ApprovalStatus {
  waiting,
  approved,
  rejected;

  static ApprovalStatus? fromApi(String? s) => switch (s) {
    'pending' => waiting,
    'approved' => approved,
    'rejected' => rejected,
    _ => null,
  };
}

/// One `approval_queue` row.
class ApprovalRequest {
  const ApprovalRequest({
    required this.id,
    required this.kind,
    required this.amountMinor,
    required this.currency,
    required this.payee,
    required this.vendorName,
    required this.requestedBy,
    this.reason,
    this.source,
    this.caseNumber,
    this.isMine = false,
    this.onVendorTeam = false,
    this.status = ApprovalStatus.waiting,
    this.createdAt,
  });

  factory ApprovalRequest.fromJson(Map<String, Object?> j) {
    final context = switch (j['context']) {
      final Map<Object?, Object?> m => m.cast<String, Object?>(),
      _ => const <String, Object?>{},
    };
    return ApprovalRequest(
      id: j['request_id']! as String,
      kind: ApprovalKind.fromApi(j['kind'] as String?),
      amountMinor: (j['amount_minor']! as num).toInt(),
      currency: j['currency']! as String,
      payee: j['payee'] as String? ?? '',
      vendorName: j['vendor_name'] as String? ?? '',
      requestedBy: j['requested_by'] as String? ?? 'another person',
      reason: j['reason'] as String?,
      source: context['source'] as String?,
      caseNumber: context['case_number'] as String?,
      isMine: j['is_mine'] == true,
      onVendorTeam: j['on_vendor_team'] == true,
      createdAt: DateTime.tryParse(j['created_at'] as String? ?? ''),
    );
  }

  final String id;
  final ApprovalKind kind;
  final int amountMinor;
  final String currency;

  /// Who gets the money ("Harlow Physio", "Ledgerly").
  final String payee;
  final String vendorName;

  /// Who asked, as the server names them.
  final String requestedBy;
  final String? reason;

  /// Refunds: where the refund came from (`context.source`, e.g. 'dispute')
  /// and the case number when there is one.
  final String? source;
  final String? caseNumber;

  /// The signed-in person asked for this (server-side check).
  final bool isMine;

  /// The signed-in person is on this vendor's team (server-side check).
  final bool onVendorTeam;
  final ApprovalStatus status;
  final DateTime? createdAt;

  /// What it is for ("Nimbus HR dispute", "payout").
  String get context => switch (kind) {
    ApprovalKind.refund => '$vendorName ${source ?? 'refund'}'.trim(),
    ApprovalKind.release => 'payout',
    ApprovalKind.unknown => vendorName,
  };

  /// Whether this screen offers Approve and Reject. The server checks again.
  bool get canDecide => kind != ApprovalKind.unknown && !isMine && !onVendorTeam;

  ApprovalRequest withStatus(ApprovalStatus s) => ApprovalRequest(
    id: id,
    kind: kind,
    amountMinor: amountMinor,
    currency: currency,
    payee: payee,
    vendorName: vendorName,
    requestedBy: requestedBy,
    reason: reason,
    source: source,
    caseNumber: caseNumber,
    isMine: isMine,
    onVendorTeam: onVendorTeam,
    status: s,
    createdAt: createdAt,
  );
}

/// Finance and admin see the second-approver queue (`approval_queue`).
bool canSeeApprovalQueue(StaffRole? role) => role == StaffRole.finance || role == StaffRole.admin;

/// Requests waiting for a second approver, as the server has them. Empty,
/// without a call, for anyone but finance and admin.
final approvalRequestsProvider = FutureProvider.autoDispose<List<ApprovalRequest>>((ref) async {
  if (!canSeeApprovalQueue(ref.watch(staffRoleProvider))) return const [];
  return ref.watch(disputeRepositoryProvider).pendingApprovals();
});

/// The approval queue as staff see it during this visit: the waiting
/// requests, plus those decided here (shown with their outcome).
final approvalQueueProvider = AsyncNotifierProvider.autoDispose<ApprovalQueue, List<ApprovalRequest>>(
  ApprovalQueue.new,
);

class ApprovalQueue extends AsyncNotifier<List<ApprovalRequest>> {
  final _decided = <String, ApprovalRequest>{};

  @override
  Future<List<ApprovalRequest>> build() async {
    final waiting = await ref.watch(approvalRequestsProvider.future);
    final merged = [
      for (final r in waiting)
        if (!_decided.containsKey(r.id)) r,
      ..._decided.values,
    ];
    final order = {
      for (final (i, r) in [...waiting, ..._decided.values].indexed) r.id: i,
    };
    merged.sort((a, b) {
      final (ta, tb) = (a.createdAt, b.createdAt);
      if (ta != null && tb != null && ta != tb) return ta.compareTo(tb);
      return order[a.id]!.compareTo(order[b.id]!);
    });
    return merged;
  }

  /// `decide_approval(p_request_id, p_approve)`, then a fresh read. Throws
  /// AdminApiException (SECOND_ADMIN_REQUIRED, RATE_LIMITED,
  /// REAUTH_REQUIRED…) for the screen to show.
  Future<void> decide(String id, {required bool approve}) async {
    final status = await ref.read(disputeRepositoryProvider).decideApproval(id, approve: approve);
    final r = state.value?.where((r) => r.id == id).firstOrNull;
    if (r != null) _decided[id] = r.withStatus(status);
    ref.invalidate(approvalRequestsProvider);
  }
}
