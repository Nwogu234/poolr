import 'package:meta/meta.dart';

/// A member's feedback on the vendor of one seat, from `member_feedback`.
/// [ratings] are 1 to 5 by key (`delivery`, `value`, `support`).
@immutable
class VendorFeedback {
  const VendorFeedback({required this.seatId, required this.ratings, this.comment, this.visibleToVendor = true});

  final String seatId;
  final Map<String, int> ratings;
  final String? comment;

  /// "Show my comment to the vendor": on by default. The vendor sees a
  /// shown comment with the member's business type and town only.
  final bool visibleToVendor;

  VendorFeedback copyWith({bool? visibleToVendor}) => VendorFeedback(
    seatId: seatId,
    ratings: ratings,
    comment: comment,
    visibleToVendor: visibleToVendor ?? this.visibleToVendor,
  );
}

/// A refused feedback save, with the contract error code.
class FeedbackException implements Exception {
  const FeedbackException(this.code);

  final String code;

  static const hasPaymentDetails = 'COMMENT_HAS_PAYMENT_DETAILS';
  static const rateLimited = 'RATE_LIMITED';

  @override
  String toString() => 'FeedbackException($code)';
}
