import '../models/feedback.dart';
import '../repositories/feedback_repository.dart';

/// In-memory feedback, empty unless seeded. Refuses comments that look like
/// they hold card or bank numbers, as the server does.
class MockFeedbackRepository implements FeedbackRepository {
  MockFeedbackRepository({List<VendorFeedback> seed = const []}) : _bySeat = {for (final f in seed) f.seatId: f};

  final Map<String, VendorFeedback> _bySeat;

  static final _cardOrBank = RegExp(r'(\d[ -]?){12,19}|\b\d{2}-\d{2}-\d{2}\b|\b\d{8}\b');

  /// Every save, oldest first (for tests).
  final saved = <VendorFeedback>[];

  @override
  Future<VendorFeedback?> load(String seatId) async => _bySeat[seatId];

  @override
  Future<void> save({required VendorFeedback feedback, VendorFeedback? previous}) async {
    if (_cardOrBank.hasMatch(feedback.comment ?? '')) {
      throw const FeedbackException(FeedbackException.hasPaymentDetails);
    }
    _bySeat[feedback.seatId] = feedback;
    saved.add(feedback);
  }
}
