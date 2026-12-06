import 'dart:async';

import '../models/dispute.dart';
import '../models/money.dart';
import '../repositories/disputes_repository.dart';

/// In-memory cases seeded with the "Problems and disputes" board: the open
/// Clearcall case being reviewed and the settled Brightdesk refund.
class MockDisputesRepository implements DisputesRepository {
  MockDisputesRepository({this.userId = 'u_aisha', List<Dispute>? disputes})
    : _disputes = [...?disputes ?? sampleDisputes];

  /// The signed-in member; evidence must sit in their own folder.
  final String userId;
  final List<Dispute> _disputes;
  final _changes = StreamController<void>.broadcast();
  var _next = 100;

  static final _cardOrBank = RegExp(r'(\d[ -]?){12,19}|\b\d{2}-\d{2}-\d{2}\b|\b\d{8}\b');

  /// Board sample data. Includes a staff-only `ai` event to prove it never
  /// reaches the member's timeline.
  static final sampleDisputes = [
    Dispute(
      id: 'dsp_clearcall',
      caseNumber: '2041',
      seatId: 's_clearcall',
      poolId: 'p_clearcall_1',
      vendorId: 'v_clearcall',
      vendorName: 'Clearcall',
      category: 'not_as_described',
      details: 'Calls dropping since setup',
      wantedFix: 'give_what_promised',
      evidence: const ['u_aisha/calls-1.png', 'u_aisha/calls-2.png', 'u_aisha/calls-3.png'],
      status: DisputeStatus.escalated,
      openedAt: DateTime(2026, 12, 2, 10),
      vendorReplyDue: DateTime(2026, 12, 4, 10),
      decideBy: DateTime(2026, 12, 9),
      heldChargeIds: const ['ch_clearcall_dec'],
      events: [
        DisputeEvent(
          id: 'de1',
          disputeId: 'dsp_clearcall',
          actorRole: DisputeActor.member,
          body: 'Calls dropping since setup',
          createdAt: DateTime(2026, 12, 2, 10),
        ),
        DisputeEvent(
          id: 'de2',
          disputeId: 'dsp_clearcall',
          actorRole: DisputeActor.vendor,
          body: "We're replacing your router config",
          createdAt: DateTime(2026, 12, 3, 15),
        ),
        DisputeEvent(
          id: 'de3',
          disputeId: 'dsp_clearcall',
          actorRole: DisputeActor.ai,
          body: 'Staff-only summary: never shown to members.',
          createdAt: DateTime(2026, 12, 5, 9),
        ),
      ],
    ),
    Dispute(
      id: 'dsp_brightdesk',
      caseNumber: '1873',
      seatId: 's_brightdesk',
      poolId: 'p_brightdesk_1',
      vendorId: 'v_brightdesk',
      vendorName: 'Brightdesk',
      category: 'charged_wrongly',
      details: 'Charged after I left',
      wantedFix: 'refund_this_month',
      status: DisputeStatus.decided,
      openedAt: DateTime(2026, 10, 9),
      outcome: 'upheld',
      refund: const Money.whole(19, 'GBP'),
      decidedAt: DateTime(2026, 10, 20),
    ),
  ];

  List<Dispute> get _sorted => [..._disputes]..sort((a, b) => b.openedAt.compareTo(a.openedAt));

  @override
  Stream<List<Dispute>> watchDisputes() async* {
    yield _sorted;
    yield* _changes.stream.map((_) => _sorted);
  }

  @override
  Future<void> addMessage(String disputeId, String body, {List<String> evidencePaths = const []}) async {
    if (_cardOrBank.hasMatch(body)) throw const DisputeException(DisputeException.hasPaymentDetails);
    if (evidencePaths.any((p) => !p.startsWith('$userId/') || p.contains('..'))) {
      throw const DisputeException('NOT_ALLOWED');
    }
    final i = _disputes.indexWhere((d) => d.id == disputeId);
    if (i < 0) throw const DisputeException('NOT_FOUND');
    final d = _disputes[i];
    _disputes[i] = Dispute(
      id: d.id,
      caseNumber: d.caseNumber,
      seatId: d.seatId,
      poolId: d.poolId,
      vendorId: d.vendorId,
      vendorName: d.vendorName,
      category: d.category,
      details: d.details,
      wantedFix: d.wantedFix,
      evidence: [...d.evidence, ...evidencePaths],
      status: d.status,
      openedAt: d.openedAt,
      vendorReplyDue: d.vendorReplyDue,
      decideBy: d.decideBy,
      outcome: d.outcome,
      refund: d.refund,
      decidedAt: d.decidedAt,
      heldChargeIds: d.heldChargeIds,
      events: [
        ...d.events,
        DisputeEvent(
          id: 'de${_next++}',
          disputeId: d.id,
          actorRole: DisputeActor.member,
          body: body,
          createdAt: DateTime.now(),
        ),
      ],
    );
    _changes.add(null);
  }
}
