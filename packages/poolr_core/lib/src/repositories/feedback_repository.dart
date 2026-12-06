import '../models/feedback.dart';

abstract interface class FeedbackRepository {
  /// The member's own feedback for [seatId], or null if none yet.
  Future<VendorFeedback?> load(String seatId);

  /// Saves [feedback]. [previous] is what [load] returned, so an edit that
  /// only flips the "show my comment" switch can be saved on its own.
  /// Throws [FeedbackException] when refused.
  Future<void> save({required VendorFeedback feedback, VendorFeedback? previous});
}
