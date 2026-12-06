import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/backend.dart';
import 'inspection_repository.dart';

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
    this.reply = const InspectionReply(),
  });

  final String id;
  final String quarter;
  final DateTime vendorReplyDue;

  /// Reply date written out ("Saturday 19 December"). The board says
  /// Friday, but 19 December 2026 is a Saturday: the weekday now comes
  /// from the date.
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

  /// The vendor's reply as the backend has it (empty until they reply).
  final InspectionReply reply;
}

/// The latest inspection sent to the signed-in vendor (status
/// `sent_to_vendor` or later, read under RLS), or null when there is none.
final draftInspectionProvider = FutureProvider<DraftInspection?>((ref) async {
  final vendorId = ref.watch(currentVendorProvider.select((v) => v?.vendorId));
  if (vendorId == null) return null;
  return InspectionRepository(ref.watch(poolrApiProvider)).latest(vendorId);
});

/// `reply_inspection` kind.
enum ReplyKind {
  factWrong('fact_wrong', 'A fact is wrong'),
  missingContext('missing_context', 'Missing context'),
  general('general', 'General comment');

  const ReplyKind(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static ReplyKind? fromApi(Object? value) {
    for (final k in values) {
      if (k.apiValue == value) return k;
    }
    return null;
  }
}

enum ReplyStatus { draft, replied, accepted }

/// The vendor's reply form. Starts from what the backend has (empty for a
/// new draft); `reply_inspection` / `accept_inspection` send it.
class InspectionReply {
  const InspectionReply({
    this.kind = ReplyKind.factWrong,
    this.text = '',
    this.showPublic = true,
    this.status = ReplyStatus.draft,
  });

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
  // Rebuilt only when fresh data arrives (not while it refreshes), so a
  // reply being typed isn't cleared.
  @override
  InspectionReply build() =>
      ref.watch(draftInspectionProvider.select((v) => v.value))?.reply ?? const InspectionReply();

  void setKind(ReplyKind kind) => state = state.copyWith(kind: kind);
  void setText(String text) => state = state.copyWith(text: text);
  void setShowPublic(bool value) => state = state.copyWith(showPublic: value);
}

final inspectionReplyProvider = NotifierProvider<InspectionReplyNotifier, InspectionReply>(InspectionReplyNotifier.new);
