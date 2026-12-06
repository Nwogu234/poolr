import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../routes.dart';

enum Risk { high, medium, low }

/// What kind of work a queue item is, and which page opens it.
enum QueueKind {
  dispute('Dispute', Routes.disputes),
  vetting('Vetting', Routes.vetting),
  inspection('Inspection', Routes.inspections),
  removal('Removal', Routes.disputes),
  resources('Resources', Routes.resources),
  category('Category', Routes.vendors);

  const QueueKind(this.label, this.route);

  final String label;
  final String route;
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
    this.overdue = false,
    this.assignedToMe = false,
  });

  final Risk risk;
  final String title;
  final QueueKind kind;

  /// Two-letter code, e.g. 'UK'.
  final String country;

  /// Why it's here, in a few words (Claude's sort reason).
  final String why;

  /// Due text as the board shows it ("Overdue 1 day", "Today", "Mon 8 Dec", "–").
  final String due;
  final bool overdue;
  final bool assignedToMe;
}

/// The figures above the queue and the rows in it.
class QueueSummary {
  const QueueSummary({
    required this.waiting,
    required this.overdue,
    required this.heldMinor,
    required this.currency,
    required this.openDisputes,
    required this.inspectionsDueThisMonth,
    required this.counts,
    required this.assignedToMe,
    required this.items,
  });

  final int waiting;
  final int overdue;
  final int heldMinor;
  final String currency;
  final int openDisputes;
  final int inspectionsDueThisMonth;

  /// Items waiting per kind, for the filter pills.
  final Map<QueueKind, int> counts;
  final int assignedToMe;

  /// Sorted by risk to members' money first, then by deadline.
  final List<QueueItem> items;
}

/// Sample data from board A1 until the admin views are wired.
const sampleQueue = QueueSummary(
  waiting: 12,
  overdue: 2,
  heldMinor: 231800,
  currency: 'GBP',
  openDisputes: 4,
  inspectionsDueThisMonth: 17,
  counts: {QueueKind.dispute: 4, QueueKind.vetting: 5, QueueKind.inspection: 3},
  assignedToMe: 6,
  items: [
    QueueItem(
      risk: Risk.high,
      title: 'Kettle & Co vs Clearbooks',
      kind: QueueKind.dispute,
      country: 'UK',
      why: 'Setup 12 days late, £480 held',
      due: 'Overdue 1 day',
      overdue: true,
      assignedToMe: true,
    ),
    QueueItem(
      risk: Risk.high,
      title: 'Swiftsign Inc',
      kind: QueueKind.vetting,
      country: 'US',
      why: "Claude: bank name doesn't match company",
      due: 'Overdue 3 hrs',
      overdue: true,
    ),
    QueueItem(
      risk: Risk.medium,
      title: 'Clearcall Ltd',
      kind: QueueKind.vetting,
      country: 'UK',
      why: 'Test login received, ready for review',
      due: 'Today',
      assignedToMe: true,
    ),
    QueueItem(
      risk: Risk.medium,
      title: 'Payflow Ltd',
      kind: QueueKind.inspection,
      country: 'UK',
      why: 'Claude draft ready, score 74',
      due: 'Mon 8 Dec',
      assignedToMe: true,
    ),
    QueueItem(
      risk: Risk.medium,
      title: 'Payflow asks to remove Glow Studio',
      kind: QueueKind.removal,
      country: 'UK',
      why: 'Reason given: abusive messages to support',
      due: 'Tue 9 Dec',
    ),
    QueueItem(
      risk: Risk.medium,
      title: 'Nimbus HR',
      kind: QueueKind.dispute,
      country: 'UK',
      why: '3rd flag in 30 days',
      due: 'Tue 9 Dec',
      assignedToMe: true,
    ),
    QueueItem(
      risk: Risk.low,
      title: '"Free GDPR template" post',
      kind: QueueKind.resources,
      country: 'UK',
      why: 'Sponsored post to check',
      due: 'Wed 10 Dec',
    ),
    QueueItem(
      risk: Risk.low,
      title: 'Cyber insurance',
      kind: QueueKind.category,
      country: 'UK',
      why: '38 searches, 2 member pools, no vendor',
      due: '–',
    ),
  ],
);

/// The queue. Replaced by the admin risk-queue view when wiring lands.
final queueProvider = Provider<QueueSummary>((ref) => sampleQueue);

/// Count on the "Risk queue" link in the side navigation.
final queueCountProvider = Provider<int>((ref) => ref.watch(queueProvider).waiting);
