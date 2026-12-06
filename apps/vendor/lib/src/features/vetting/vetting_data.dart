import 'package:flutter_riverpod/flutter_riverpod.dart';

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

/// A vendor's vetting application (`vetting_applications`) as the page
/// shows it, with what the reviewer is asking for.
class VettingApplication {
  const VettingApplication({
    required this.tradingName,
    required this.stages,
    required this.requestTitle,
    required this.requestBody,
    required this.reviewChecks,
    required this.answers,
    required this.contactName,
  });

  /// "Clearcall", used in "Clearcall's application".
  final String tradingName;
  final List<VettingStage> stages;

  /// The one thing the reviewer needs ("A test account for our reviewer").
  final String requestTitle;
  final String requestBody;

  /// "What the review looks at" bullets.
  final List<String> reviewChecks;
  final List<VettingAnswer> answers;

  /// The vetting contact ("Poolr Vendor Team").
  final String contactName;
}

/// Clearcall Ltd from board V1, a vendor still in vetting.
final vettingApplicationProvider = Provider<VettingApplication>(
  (ref) => const VettingApplication(
    tradingName: 'Clearcall',
    stages: [
      VettingStage(title: '1. Application', note: 'Done 28 Nov', state: VettingStageState.done),
      VettingStage(title: '2. Identity and company', note: 'Done 29 Nov', state: VettingStageState.done),
      VettingStage(title: '3. Product review', note: 'In progress · due 4 Dec', state: VettingStageState.current),
      VettingStage(title: '4. Terms check', note: 'Next', state: VettingStageState.upcoming),
      VettingStage(title: '5. Approved, Vetted badge', note: 'Then your first pool', state: VettingStageState.upcoming),
    ],
    requestTitle: 'A test account for our reviewer',
    requestBody:
        "We'd like to try Clearcall as a real customer would: set up a number, make and receive calls. "
        'Please share a login for a test account.',
    reviewChecks: [
      'Does the product do what your listing says?',
      'Is it ready for small businesses without a sales call?',
      'Is support reachable, and how fast does it reply?',
      'Are all costs inside one price, with no extra fees?',
    ],
    answers: [
      VettingAnswer(label: 'Company', value: 'Clearcall Ltd'),
      VettingAnswer(label: 'Selling in', value: 'United Kingdom'),
      VettingAnswer(label: 'Category', value: 'Business phones'),
      VettingAnswer(label: 'Bank account', value: 'Verified'),
    ],
    contactName: 'Poolr Vendor Team',
  ),
);
