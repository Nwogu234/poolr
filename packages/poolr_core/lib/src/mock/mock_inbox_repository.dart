import '../models/inbox.dart';
import '../repositories/inbox_repository.dart';
import 'sample_data.dart';

/// Serves the board Inbox messages.
class MockInboxRepository implements InboxRepository {
  @override
  Stream<List<InboxItem>> watchItems() => Stream.value(SampleData.inbox);
}
