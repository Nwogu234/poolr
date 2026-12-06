import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import 'feedback_mapper.dart';

/// [FeedbackRepository] on Supabase: reads the member's own
/// `member_feedback` row, writes with `give_feedback`, and saves a change to
/// only the "show my comment" switch with `set_feedback_visibility`.
class SupabaseFeedbackRepository implements FeedbackRepository {
  SupabaseFeedbackRepository(this._api);

  final PoolrApi _api;

  @override
  Future<VendorFeedback?> load(String seatId) async {
    final rows = await _api.select('member_feedback', columns: feedbackColumns, eq: {'seat_id': seatId}, limit: 1);
    return rows.isEmpty ? null : vendorFeedbackFromRow(rows.first);
  }

  @override
  Future<void> save({required VendorFeedback feedback, VendorFeedback? previous}) async {
    final comment = normalizeFeedbackComment(feedback.comment);
    final sameContent =
        previous != null &&
        previous.seatId == feedback.seatId &&
        _sameRatings(previous.ratings, feedback.ratings) &&
        normalizeFeedbackComment(previous.comment) == comment;
    try {
      if (sameContent) {
        if (previous.visibleToVendor == feedback.visibleToVendor) return; // Nothing changed.
        await _api.rpc<Object?>(
          'set_feedback_visibility',
          params: {'p_seat_id': feedback.seatId, 'p_visible': feedback.visibleToVendor},
        );
        return;
      }
      // Security: always send the switch's value, on edits too, so the
      // server never keeps an older "shown" setting by default.
      await _api.rpc<Object?>(
        'give_feedback',
        params: {
          'p_seat_id': feedback.seatId,
          'p_ratings': feedback.ratings,
          'p_comment': comment,
          'p_visible_to_vendor': feedback.visibleToVendor,
        },
      );
    } on PoolrRpcException catch (e) {
      throw FeedbackException(e.code);
    }
  }

  static bool _sameRatings(Map<String, int> a, Map<String, int> b) =>
      a.length == b.length && a.entries.every((e) => b[e.key] == e.value);
}
