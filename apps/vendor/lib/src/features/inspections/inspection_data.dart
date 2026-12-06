import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../routes.dart';

/// One row of `inspections.area_scores`, as the vendor sees it.
class AreaScore {
  const AreaScore({
    required this.area,
    required this.score,
    required this.max,
    required this.evidence,
    required this.evidenceRoute,
  });

  final String area;
  final int score;
  final int max;

  /// Short evidence label shown as a link ("41 setups").
  final String evidence;

  /// Where the evidence link goes (board: this page, or Deals and pricing).
  final String evidenceRoute;

  double get fraction => score / max;
}

/// A past published inspection ("Q3 2026 · Good · 74").
class PastReport {
  const PastReport({required this.quarter, required this.grade, required this.detail});

  final String quarter;
  final String grade;
  final String detail;
}

/// The draft inspection sent to the vendor (`inspections`, status `sent_to_vendor`).
class DraftInspection {
  const DraftInspection({
    required this.id,
    required this.quarter,
    required this.vendorReplyDue,
    required this.vendorReplyDueLabel,
    required this.score,
    required this.grade,
    required this.summary,
    required this.gradeBands,
    required this.areaScores,
    required this.strengths,
    required this.improvements,
    required this.howMade,
    required this.nextInspection,
    required this.pastReports,
  });

  final String id;
  final String quarter;
  final DateTime vendorReplyDue;

  /// Reply date as the board writes it. Note: the board says Friday, but
  /// 19 December 2026 is a Saturday; the board's words are kept.
  final String vendorReplyDueLabel;
  final int score;
  final String grade;
  final String summary;
  final String gradeBands;
  final List<AreaScore> areaScores;
  final List<String> strengths;
  final List<String> improvements;
  final String howMade;
  final String nextInspection;
  final List<PastReport> pastReports;
}

/// Sample draft, word for word from board V6.
final draftInspectionProvider = Provider<DraftInspection>(
  (ref) => DraftInspection(
    id: 'insp_payflow_2026q4',
    quarter: 'Q4 2026',
    vendorReplyDue: DateTime(2026, 12, 19),
    vendorReplyDueLabel: 'Friday 19 December',
    score: 74,
    grade: 'Good',
    summary:
        'Payflow delivers reliably and members renew. Replies to members are slow, and the listing leaves out '
        'support hours. Fixing those two would likely reach Outstanding.',
    gradeBands: 'Good is 60 to 84. Outstanding is 85 and above.',
    areaScores: const [
      AreaScore(area: 'Delivery on time', score: 24, max: 25, evidence: '41 setups', evidenceRoute: Routes.inspections),
      AreaScore(
        area: 'Renewals and value',
        score: 17,
        max: 20,
        evidence: '90% renewed',
        evidenceRoute: Routes.inspections,
      ),
      AreaScore(
        area: 'Disputes and fairness',
        score: 14,
        max: 15,
        evidence: '0 upheld',
        evidenceRoute: Routes.inspections,
      ),
      AreaScore(
        area: 'Member feedback',
        score: 11,
        max: 15,
        evidence: '28 private ratings',
        evidenceRoute: Routes.inspections,
      ),
      AreaScore(
        area: 'Responsiveness',
        score: 5,
        max: 15,
        evidence: '22 hrs first reply',
        evidenceRoute: Routes.inspections,
      ),
      AreaScore(area: 'Clear listing', score: 3, max: 10, evidence: 'Listing check', evidenceRoute: Routes.deal),
    ],
    strengths: const [
      'Every one of 41 setups was done on or before the promised date.',
      '9 in 10 members renewed, above the payroll average of 7 in 10.',
      'No upheld disputes this quarter.',
    ],
    improvements: const [
      'First replies take 22 hours. Members expect 4.',
      'Support hours and the payslip limit are missing from the listing.',
      '3 members said onboarding emails were confusing.',
    ],
    howMade:
        'Claude drafted it from your delivery, renewal, dispute and feedback data. Inspector Sam Okafor checked '
        'every claim against the evidence.',
    nextInspection: 'March 2027',
    pastReports: const [
      PastReport(quarter: 'Q3 2026', grade: 'Good', detail: '74'),
      PastReport(quarter: 'Q2 2026', grade: 'Vetted', detail: 'listed on Poolr'),
    ],
  ),
);

/// `reply_inspection` kind.
enum ReplyKind {
  factWrong('fact_wrong', 'A fact is wrong'),
  missingContext('missing_context', 'Missing context'),
  general('general', 'General comment');

  const ReplyKind(this.apiValue, this.label);

  final String apiValue;
  final String label;
}

enum ReplyStatus { draft, replied, accepted }

/// The vendor's reply, kept locally until `reply_inspection` / `accept_inspection` are wired.
class InspectionReply {
  const InspectionReply({
    this.kind = ReplyKind.factWrong,
    this.text = sampleReply,
    this.showPublic = true,
    this.status = ReplyStatus.draft,
  });

  static const sampleReply =
      'Reply time: 6 of the slow replies were over the bank holiday weekend, when our auto-reply gave members '
      'the emergency line.';

  final ReplyKind kind;
  final String text;
  final bool showPublic;
  final ReplyStatus status;

  InspectionReply copyWith({ReplyKind? kind, String? text, bool? showPublic, ReplyStatus? status}) => InspectionReply(
    kind: kind ?? this.kind,
    text: text ?? this.text,
    showPublic: showPublic ?? this.showPublic,
    status: status ?? this.status,
  );
}

class InspectionReplyNotifier extends Notifier<InspectionReply> {
  @override
  InspectionReply build() => const InspectionReply();

  void setKind(ReplyKind kind) => state = state.copyWith(kind: kind);
  void setText(String text) => state = state.copyWith(text: text);
  void setShowPublic(bool value) => state = state.copyWith(showPublic: value);

  /// Later: `reply_inspection(kind, text, show_public)`.
  void send() => state = state.copyWith(status: ReplyStatus.replied);

  /// Later: `accept_inspection`.
  void accept() => state = state.copyWith(status: ReplyStatus.accepted);
}

final inspectionReplyProvider = NotifierProvider<InspectionReplyNotifier, InspectionReply>(InspectionReplyNotifier.new);
