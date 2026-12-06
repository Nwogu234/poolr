import '../models/inbox.dart';

/// The member's notifications.
abstract interface class InboxRepository {
  /// Newest first.
  Stream<List<InboxItem>> watchItems();
}
