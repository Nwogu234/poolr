import '../models/report_problem.dart';

/// Report a problem with a pool (`report_problem`, `evidence` bucket).
abstract interface class ReportProblemRepository {
  /// The member's seats they can report on, newest first.
  Future<List<ReportablePool>> reportablePools();

  /// The line from the pool terms the member agreed that backs up this
  /// problem, if any (e.g. "The pool terms you agreed list the phishing
  /// filter as included."). Plain text. Not in the contract yet.
  Future<String?> termsNote(String seatId, ProblemCategory category, String details);

  /// Uploads [file] to the `evidence` bucket in [userId]'s own folder and
  /// returns its path, `<userId>/<file>`.
  Future<String> uploadEvidence({required String userId, required EvidenceFile file});

  /// `report_problem`. Throws [ReportProblemException] when refused.
  Future<ReportProblemResult> report({
    required String seatId,
    required ProblemCategory category,
    required String details,
    required ProblemFix wantedFix,
    List<String> evidencePaths = const [],
  });
}
