import 'package:poolr_core/poolr_core.dart';

/// Columns read from `member_feedback` (RLS: the author only).
const feedbackColumns = ['seat_id', 'ratings', 'comment', 'visible_to_vendor'];

/// A `member_feedback` row -> [VendorFeedback]. Ratings outside 1 to 5 are
/// dropped.
VendorFeedback vendorFeedbackFromRow(Map<String, Object?> row) {
  final raw = row['ratings'];
  return VendorFeedback(
    seatId: row['seat_id']! as String,
    ratings: {
      if (raw is Map)
        for (final MapEntry(:key, :value) in raw.entries)
          if (key is String && value is num && value >= 1 && value <= 5) key: value.toInt(),
    },
    comment: normalizeFeedbackComment(row['comment'] as String?),
    visibleToVendor: row['visible_to_vendor'] as bool? ?? true,
  );
}

/// A blank comment is no comment, as on the server.
String? normalizeFeedbackComment(String? comment) => (comment == null || comment.trim().isEmpty) ? null : comment;
