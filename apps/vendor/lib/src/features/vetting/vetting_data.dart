import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/backend.dart';
import '../payouts/bank_check.dart';
import 'vetting_repository.dart';

/// Where a vetting stage stands, which sets its bar and title colour.
enum VettingStageState { done, current, upcoming }

/// One of the five vetting stages across the top of the page.
class VettingStage {
  const VettingStage({required this.title, required this.note, required this.state});

  /// "1. Application".
  final String title;

  /// "Done 28 Nov", "In progress · due 4 Dec", "Next".
  final String note;
  final VettingStageState state;
}

/// One "Your answers" row ("Company" / "Clearcall Ltd").
class VettingAnswer {
  const VettingAnswer({required this.label, required this.value});

  final String label;
  final String value;
}

/// What a reviewer has asked the vendor for (`requests[]`).
class VettingRequest {
  const VettingRequest({required this.id, required this.kind, required this.title, this.body});

  final String id;

  /// document, test_login, question or other.
  final String kind;

  /// "A test account for our reviewer". Written by Poolr staff; shown as
  /// plain text.
  final String title;
  final String? body;
}

/// A vendor's vetting application (`vendor_vetting_status`) as the page
/// shows it, with what the reviewer is asking for.
class VettingApplication {
  const VettingApplication({
    required this.tradingName,
    required this.status,
    required this.stages,
    required this.requests,
    required this.reviewChecks,
    required this.answers,
    required this.contactName,
    this.decisionNote,
    this.replyHours,
  });

  /// "Clearcall", used in "Clearcall's application".
  final String tradingName;

  /// Vendor status: applying, vetting, approved, declined, suspended, left.
  final String status;
  final List<VettingStage> stages;

  /// Open asks from the reviewer, oldest first. Usually one, often none.
  final List<VettingRequest> requests;

  /// Why the application was declined. Only set when [status] is declined.
  final String? decisionNote;

  /// "What the review looks at" bullets.
  final List<String> reviewChecks;
  final List<VettingAnswer> answers;

  /// The vetting contact ("Poolr Vendor Team").
  final String contactName;

  /// How fast the vetting contact usually replies, in hours.
  final int? replyHours;

  bool get declined => status == 'declined';
}

/// "What the review looks at" bullets from board V1.
// TODO(contract): vendor_vetting_status has no review checklist; this is
// the board's fixed copy until the backend sends one per stage.
const vettingReviewChecks = [
  'Does the product do what your listing says?',
  'Is it ready for small businesses without a sales call?',
  'Is support reachable, and how fast does it reply?',
  'Are all costs inside one price, with no extra fees?',
];

/// The vetting repository over the app's backend.
final vettingRepositoryProvider = Provider<VettingRepository>((ref) => VettingRepository(ref.watch(poolrApiProvider)));

/// The signed-in vendor's vetting application, from
/// `vendor_vetting_status(p_vendor_id)`.
final vettingApplicationProvider = FutureProvider<VettingApplication>((ref) async {
  final vendorId = ref.watch(currentVendorProvider.select((v) => v?.vendorId));
  if (vendorId == null) throw StateError('No vendor is signed in');
  final repo = ref.watch(vettingRepositoryProvider);
  BankCheckStatus? bankCheck;
  try {
    bankCheck = await ref.watch(bankCheckProvider.future);
  } on Object {
    // A failed bank check read only hides the bank row.
    bankCheck = null;
  }
  return repo.load(vendorId, bankCheck: bankCheck);
});
