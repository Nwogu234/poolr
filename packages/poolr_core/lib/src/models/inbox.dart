import 'package:meta/meta.dart';

/// What an inbox message is about; picks its icon and where it opens.
enum InboxKind { cardExpiring, memberJoined, comment, priceDrop, report, disputeUpdate, paymentReminder }

/// One message in the Inbox (board 2b).
@immutable
class InboxItem {
  const InboxItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.detail,
    required this.at,
    this.needsAction = false,
    this.subjectId,
  });

  final String id;
  final InboxKind kind;
  final String title;
  final String detail;
  final DateTime at;

  /// Shown under "Needs you" until dealt with.
  final bool needsAction;

  /// The pool, vendor or dispute the message is about.
  final String? subjectId;
}
