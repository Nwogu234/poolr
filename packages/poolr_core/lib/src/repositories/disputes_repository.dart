import '../models/dispute.dart';

/// The business's problems and disputes (board "Problems and disputes").
/// Reads `disputes` and `dispute_events`; writes only through RPCs.
abstract interface class DisputesRepository {
  /// Own business's cases, newest first, each with its member-visible
  /// timeline (no `ai` events). Re-emits on `dispute:{id}` changes.
  Stream<List<Dispute>> watchDisputes();

  /// `add_dispute_message`. [evidencePaths] are the member's own uploads in
  /// the `evidence` bucket (`<user id>/<file>`). Throws [DisputeException].
  Future<void> addMessage(String disputeId, String body, {List<String> evidencePaths = const []});
}
