import 'package:meta/meta.dart';

import 'pool.dart';

/// A pool comment (board 9f), from `pool_comments`. The body is plain text
/// and is always shown as text, never as HTML.
@immutable
class PoolComment {
  const PoolComment({
    required this.id,
    required this.body,
    required this.createdAt,
    required this.authorFirstName,
    this.authorBusinessName,
    this.parentId,
    this.authorStanding,
    this.isVendor = false,
    this.isPoolr = false,
    this.isQuestion = false,
    this.answeredAt,
    this.pinned = false,
    this.likes = 0,
    this.likedByMe = false,
    this.isMine = false,
    this.deleted = false,
  });

  final String id;
  final String? parentId;
  final String body;
  final DateTime createdAt;
  final String authorFirstName;
  final String? authorBusinessName;
  final Standing? authorStanding;
  final bool isVendor;
  final bool isPoolr;
  final bool isQuestion;
  final DateTime? answeredAt;
  final bool pinned;
  final int likes;
  final bool likedByMe;
  final bool isMine;

  /// Removed by its author or by staff; hidden from the thread.
  final bool deleted;

  bool get isWaitingForVendor => isQuestion && answeredAt == null;

  /// "Aisha · Bright Dental", "Payflow", "Poolr".
  String get authorLabel {
    final business = authorBusinessName?.replaceAll(RegExp(r'\s+Ltd$'), '');
    return business == null || isVendor || isPoolr ? authorFirstName : '$authorFirstName · $business';
  }

  PoolComment copyWith({int? likes, bool? likedByMe}) => PoolComment(
    id: id,
    parentId: parentId,
    body: body,
    createdAt: createdAt,
    authorFirstName: authorFirstName,
    authorBusinessName: authorBusinessName,
    authorStanding: authorStanding,
    isVendor: isVendor,
    isPoolr: isPoolr,
    isQuestion: isQuestion,
    answeredAt: answeredAt,
    pinned: pinned,
    likes: likes ?? this.likes,
    likedByMe: likedByMe ?? this.likedByMe,
    isMine: isMine,
    deleted: deleted,
  );
}

/// The comment thread for one pool.
@immutable
class PoolComments {
  const PoolComments({required this.comments, this.vendorReplyHours});

  final List<PoolComment> comments;

  /// Vendor's usual reply time ("they usually reply within a day").
  final int? vendorReplyHours;
}

/// A refused comment: `COMMENT_HAS_PAYMENT_DETAILS` or `RATE_LIMITED`.
class CommentException implements Exception {
  const CommentException(this.code);

  final String code;

  static const hasPaymentDetails = 'COMMENT_HAS_PAYMENT_DETAILS';
  static const rateLimited = 'RATE_LIMITED';

  @override
  String toString() => 'CommentException($code)';
}
