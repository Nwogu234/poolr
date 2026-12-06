import '../models/comment.dart';

abstract interface class CommentsRepository {
  Stream<PoolComments> watch(String poolId);

  /// Throws [CommentException] when refused.
  Future<void> post(String poolId, String body, {String? parentId, bool isQuestion = false});

  Future<void> setLiked(String poolId, String commentId, {required bool liked});
}
