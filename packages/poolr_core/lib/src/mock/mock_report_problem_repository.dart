import '../models/money.dart';
import '../models/report_problem.dart';
import '../repositories/report_problem_repository.dart';
import 'sample_data.dart';

/// Sample data for the "Report a problem" board.
abstract final class ReportProblemSamples {
  /// Board: "Shieldbox · £24/month · live since August".
  static final shieldbox = ReportablePool(
    seatId: 's_shieldbox',
    poolId: 'p_shieldbox_2',
    vendorName: SampleData.shieldbox.name,
    vendorBrandColor: SampleData.shieldbox.brandColor,
    price: const Money.whole(24, 'GBP'),
    startedAt: DateTime(2026, 8, 12),
  );

  static final clearcall = ReportablePool(
    seatId: 's_clearcall',
    poolId: 'p_clearcall_1',
    vendorName: SampleData.clearcall.name,
    vendorBrandColor: SampleData.clearcall.brandColor,
    price: const Money.whole(38, 'GBP'),
    startedAt: DateTime(2026, 9, 20),
  );

  static final pools = [shieldbox, clearcall];

  /// Board: what Aisha typed.
  static const details = "The phishing filter was meant to be included but they now say it's an add-on at £6 a month.";

  /// Board: the green note under "Tell us what happened".
  static const shieldboxTermsNote =
      "The pool terms you agreed list the phishing filter as included. We've attached them for you.";
}

/// In memory. Accepts only evidence it uploaded itself, in the uploader's
/// own folder, and refuses card or bank numbers, as the server does.
class MockReportProblemRepository implements ReportProblemRepository {
  MockReportProblemRepository({DateTime Function()? now}) : _now = now ?? DateTime.now;

  final DateTime Function() _now;
  final _uploaded = <String>{};
  final _openSeats = <String>{};
  var _nextCase = 1042;
  var _nextFile = 1;

  /// Every call to [report], for tests.
  final reports = <({String seatId, ProblemCategory category, String details, ProblemFix fix, List<String> paths})>[];

  static final _cardOrBank = RegExp(r'(\d[ -]?){12,19}|\b\d{2}-\d{2}-\d{2}\b|\b\d{8}\b');

  @override
  Future<List<ReportablePool>> reportablePools() async => ReportProblemSamples.pools;

  @override
  Future<String?> termsNote(String seatId, ProblemCategory category, String details) async {
    final matches =
        seatId == ReportProblemSamples.shieldbox.seatId &&
        category == ProblemCategory.notAsDescribed &&
        details.toLowerCase().contains('phishing');
    return matches ? ReportProblemSamples.shieldboxTermsNote : null;
  }

  @override
  Future<String> uploadEvidence({required String userId, required EvidenceFile file}) async {
    final path = EvidencePaths.forUpload(userId, file.name, unique: '${_nextFile++}');
    if (!EvidencePaths.isOwn(userId, path)) throw const ReportProblemException(ReportProblemException.invalidInput);
    _uploaded.add(path);
    return path;
  }

  @override
  Future<ReportProblemResult> report({
    required String seatId,
    required ProblemCategory category,
    required String details,
    required ProblemFix wantedFix,
    List<String> evidencePaths = const [],
  }) async {
    final text = details.trim();
    if (text.isEmpty || text.length > 4000) throw const ReportProblemException(ReportProblemException.invalidInput);
    if (evidencePaths.length > 10 || !evidencePaths.every(_uploaded.contains)) {
      throw const ReportProblemException(ReportProblemException.invalidInput);
    }
    if (_cardOrBank.hasMatch(text)) throw const ReportProblemException(ReportProblemException.hasPaymentDetails);
    if (!_openSeats.add(seatId)) throw const ReportProblemException(ReportProblemException.wrongState);
    reports.add((seatId: seatId, category: category, details: text, fix: wantedFix, paths: List.of(evidencePaths)));
    return ReportProblemResult(
      disputeId: 'dp_${_nextCase}',
      caseNumber: _nextCase++,
      vendorReplyDue: _addWorkingDays(_now(), 2),
      heldMinor: 2400,
    );
  }

  static DateTime _addWorkingDays(DateTime from, int days) {
    var d = from;
    var n = 0;
    while (n < days) {
      d = d.add(const Duration(days: 1));
      if (d.weekday <= DateTime.friday) n++;
    }
    return d;
  }
}
